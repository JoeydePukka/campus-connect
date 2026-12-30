// Voice messages are "CCV1" and then sound: 16,000 samples a second, one voice,
// four bits each (IMA ADPCM from a standing start). web/voice/voice.js writes and
// plays it. Every phone can play it, and it has no room for anything but sound.
const MAGIC = [0x43, 0x43, 0x56, 0x31];
const BYTES_PER_SECOND = 8000;
export const MAX_SECONDS = 120;

/** The length in whole seconds, or null if it is not a voice message. */
export function secondsOf(file: Uint8Array): number | null {
  const sound = file.length - MAGIC.length;
  if (!MAGIC.every((b, i) => file[i] === b)) return null;
  if (sound < BYTES_PER_SECOND / 2 || sound > BYTES_PER_SECOND * MAX_SECONDS) return null;
  return Math.max(1, Math.round(sound / BYTES_PER_SECOND));
}
