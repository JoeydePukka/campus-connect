// The browser side of voice messages, used by voice_device_web.dart. Browsers
// record in different formats, and not every phone plays every one. So a recording
// is turned into one plain format here: see supabase/functions/photos/voice.ts.
(() => {
  const RATE = 16000, MAGIC = [0x43, 0x43, 0x56, 0x31], MAX_SAMPLES = RATE * 120;
  const STEPS = [7, 8, 9, 10, 11, 12, 13, 14, 16, 17, 19, 21, 23, 25, 28, 31, 34, 37, 41, 45, 50, 55, 60, 66, 73, 80,
    88, 97, 107, 118, 130, 143, 157, 173, 190, 209, 230, 253, 279, 307, 337, 371, 408, 449, 494, 544, 598, 658, 724,
    796, 876, 963, 1060, 1166, 1282, 1411, 1552, 1707, 1878, 2066, 2272, 2499, 2749, 3024, 3327, 3660, 4026, 4428,
    4871, 5358, 5894, 6484, 7132, 7845, 8630, 9493, 10442, 11487, 12635, 13899, 15289, 16818, 18500, 20350, 22385,
    24623, 27086, 29794, 32767];
  const TURN = [-1, -1, -1, -1, 2, 4, 6, 8];

  // Both directions move through the same states, so they cannot drift apart.
  const decoder = () => {
    let value = 0, at = 0;
    return {
      get value() { return value; },
      get step() { return STEPS[at]; },
      take(code) {
        const step = STEPS[at];
        let change = step >> 3;
        if (code & 4) change += step;
        if (code & 2) change += step >> 1;
        if (code & 1) change += step >> 2;
        value = Math.max(-32768, Math.min(32767, value + (code & 8 ? -change : change)));
        at = Math.max(0, Math.min(88, at + TURN[code & 7]));
        return value;
      },
    };
  };

  const encode = (samples) => {
    const count = Math.min(samples.length, MAX_SAMPLES) & ~1;
    let peak = 0;
    for (let i = 0; i < count; i++) peak = Math.max(peak, Math.abs(samples[i]));
    const gain = Math.min(4, peak ? 0.9 / peak : 1) * 32767; // Quiet microphones are made louder.
    const out = new Uint8Array(4 + count / 2);
    out.set(MAGIC);
    const state = decoder();
    for (let i = 0; i < count; i++) {
      let gap = samples[i] * gain - state.value, step = state.step, code = 0;
      if (gap < 0) { code = 8; gap = -gap; }
      if (gap >= step) { code |= 4; gap -= step; }
      step >>= 1;
      if (gap >= step) { code |= 2; gap -= step; }
      step >>= 1;
      if (gap >= step) code |= 1;
      state.take(code);
      out[4 + (i >> 1)] |= i & 1 ? code << 4 : code;
    }
    return out;
  };

  // As a WAV file, which every browser plays.
  const decode = (file) => {
    if (!MAGIC.every((b, i) => file[i] === b)) return null;
    const count = (file.length - 4) * 2;
    const view = new DataView(new ArrayBuffer(44 + count * 2));
    const word = (at, text) => [...text].forEach((c, i) => view.setUint8(at + i, c.charCodeAt(0)));
    word(0, 'RIFF'); view.setUint32(4, 36 + count * 2, true); word(8, 'WAVEfmt ');
    view.setUint32(16, 16, true); view.setUint16(20, 1, true); view.setUint16(22, 1, true);
    view.setUint32(24, RATE, true); view.setUint32(28, RATE * 2, true);
    view.setUint16(32, 2, true); view.setUint16(34, 16, true);
    word(36, 'data'); view.setUint32(40, count * 2, true);
    const state = decoder();
    for (let i = 0; i < count; i++) {
      const byte = file[4 + (i >> 1)];
      view.setInt16(44 + i * 2, state.take(i & 1 ? byte >> 4 : byte & 15), true);
    }
    return new Uint8Array(view.buffer);
  };

  let recording = null; // { stream, recorder, parts }
  let asked = 0;
  const release = (r) => r.stream.getTracks().forEach((t) => t.stop()); // Turns the microphone light off.

  // One player, so two messages never talk over each other.
  let audio = null, address = null, report = null, clock = null;
  const tell = (ended) => report?.(audio.currentTime * 1000, ended);
  const player = () => {
    if (audio) return audio;
    audio = new Audio();
    audio.addEventListener('ended', () => { clearInterval(clock); tell(true); });
    return audio;
  };
  const quiet = () => { clearInterval(clock); audio?.pause(); };

  window.campusConnectVoice = {
    encode,
    decode,
    get supported() {
      return !!(navigator.mediaDevices?.getUserMedia && window.MediaRecorder && window.OfflineAudioContext);
    },

    // False when the microphone is missing or not allowed.
    async start() {
      this.cancel();
      const mine = ++asked;
      let stream;
      try {
        stream = await navigator.mediaDevices.getUserMedia(
          { audio: { channelCount: 1, echoCancellation: true, noiseSuppression: true } });
      } catch {
        return false;
      }
      const r = { stream, parts: [] };
      // Cancelled while the browser was asking for permission.
      if (mine !== asked) { release(r); return false; }
      try {
        r.recorder = new MediaRecorder(stream);
        r.recorder.addEventListener('dataavailable', (e) => r.parts.push(e.data));
        r.recorder.start();
      } catch {
        release(r);
        return false;
      }
      recording = r;
      return true;
    },

    // Null when there is nothing worth sending.
    async stop() {
      const r = recording;
      recording = null;
      if (!r) return null;
      try {
        if (r.recorder.state !== 'inactive') {
          await new Promise((done) => { r.recorder.addEventListener('stop', done); r.recorder.stop(); });
        }
      } finally {
        release(r);
      }
      try {
        const file = await new Blob(r.parts, { type: r.recorder.mimeType }).arrayBuffer();
        // Decoding for this context also brings the sound to its rate.
        const sound = await new OfflineAudioContext(1, 1, RATE).decodeAudioData(file);
        const samples = sound.getChannelData(0).slice();
        for (let c = 1; c < sound.numberOfChannels; c++) {
          const other = sound.getChannelData(c);
          for (let i = 0; i < samples.length; i++) samples[i] += other[i];
        }
        return samples.length < RATE / 2 ? null : encode(samples);
      } catch {
        return null;
      }
    },

    cancel() {
      asked++;
      const r = recording;
      recording = null;
      if (!r) return;
      if (r.recorder.state !== 'inactive') r.recorder.stop();
      release(r);
    },

    // Must run directly after a tap: iPhones then let the same player start later,
    // when the message has been downloaded.
    prepare() {
      quiet();
      report = null;
      const a = player();
      a.src = 'data:audio/wav;base64,UklGRiQAAABXQVZFZm10IBAAAAABAAEAgD4AAAB9AAACABAAZGF0YQAAAAA=';
      a.play().catch(() => {});
    },

    async play(file, from, onReport) {
      const sound = decode(file);
      if (!sound) return false;
      quiet();
      const a = player();
      if (address) URL.revokeObjectURL(address);
      address = URL.createObjectURL(new Blob([sound], { type: 'audio/wav' }));
      report = null;
      a.src = address;
      try {
        a.currentTime = from / 1000;
        await a.play();
      } catch {
        return false;
      }
      report = onReport;
      clock = setInterval(() => tell(false), 200);
      return true;
    },

    pause: quiet,
  };
})();
