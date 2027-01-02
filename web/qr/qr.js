// The browser side of QR codes, used by qr_device_web.dart: reading one with the
// camera or from a picture, and handing out a picture of one.
// jsQR.js is jsQR 1.4.0 (Apache 2.0, github.com/cozmo/jsQR), unchanged, and is
// loaded only when it is needed. Nothing that the camera sees leaves the device.
(() => {
  const SIDE = 640; // Enough to read a code, and quick on slow phones.
  const own = document.currentScript?.src ?? '';
  let reader;

  // With the version that qr.js came with, so an old copy is never kept.
  const loadReader = () => reader ??= new Promise((done, failed) => {
    const script = document.createElement('script');
    script.src = own.replace('qr.js', 'jsQR.js');
    script.onload = () => done(window.jsQR);
    script.onerror = () => { reader = undefined; script.remove(); failed(new Error('reader')); };
    document.head.append(script);
  });

  // What the code in a picture or a video frame says, or null.
  const read = (jsQR, canvas, source, width, height, side) => {
    const scale = Math.min(1, side / Math.max(width, height));
    canvas.width = Math.max(1, Math.round(width * scale));
    canvas.height = Math.max(1, Math.round(height * scale));
    const draw = canvas.getContext('2d', { willReadFrequently: true });
    draw.fillStyle = '#fff'; // Behind pictures with transparency.
    draw.fillRect(0, 0, canvas.width, canvas.height);
    draw.drawImage(source, 0, 0, canvas.width, canvas.height);
    const { data } = draw.getImageData(0, 0, canvas.width, canvas.height);
    return jsQR(data, canvas.width, canvas.height)?.data || null;
  };

  const readFile = async (file) => {
    const address = URL.createObjectURL(file);
    try {
      const jsQR = await loadReader();
      const image = new Image();
      image.src = address;
      await image.decode();
      const canvas = document.createElement('canvas');
      // A small code in a screenshot needs more detail, a blurred one less.
      for (const side of [1000, 1800, 500]) {
        const text = read(jsQR, canvas, image, image.naturalWidth, image.naturalHeight, side);
        if (text) return text;
      }
      return null;
    } finally {
      URL.revokeObjectURL(address);
    }
  };

  const element = (tag, style, text = '') => {
    const made = document.createElement(tag);
    made.style.cssText = style;
    made.textContent = text;
    return made;
  };

  let open = false;

  // Fills the screen with the camera until a code is read or it is closed.
  // Resolves with the text, or null.
  const scan = (words) => new Promise((done) => {
    if (open) return done(null);
    open = true;
    const before = document.activeElement;
    const button = 'font:600 16px system-ui,sans-serif;padding:12px 20px;border:0;border-radius:24px;cursor:pointer;';
    const page = element('div', 'position:fixed;inset:0;z-index:2147483000;background:#000;color:#fff;'
      + 'font:16px/1.4 system-ui,sans-serif;display:flex;flex-direction:column;justify-content:space-between;'
      + 'padding:max(16px,env(safe-area-inset-top)) 16px max(24px,env(safe-area-inset-bottom));box-sizing:border-box;');
    page.dir = words.rtl ? 'rtl' : 'ltr';
    page.setAttribute('role', 'dialog');
    page.setAttribute('aria-modal', 'true');
    page.setAttribute('aria-label', words.title);
    const video = element('video', 'position:absolute;inset:0;width:100%;height:100%;object-fit:cover;');
    video.muted = true;
    video.setAttribute('playsinline', ''); // Or iPhones open their own player.
    const frame = element('div', 'position:absolute;left:50%;top:46%;width:min(68vw,300px);aspect-ratio:1;'
      + 'transform:translate(-50%,-50%);border:3px solid #fff;border-radius:24px;box-shadow:0 0 0 200vmax rgba(0,0,0,.45);');
    const top = element('div', 'position:relative;display:flex;justify-content:space-between;align-items:center;gap:12px;');
    const close = element('button', button + 'background:rgba(0,0,0,.6);color:#fff;', words.close);
    top.append(element('strong', 'font-size:18px;', words.title), close);
    const bottom = element('div', 'position:relative;text-align:center;');
    const message = element('p', 'margin:0 auto 16px;max-width:420px;text-shadow:0 1px 3px #000;', words.hint);
    message.setAttribute('role', 'status');
    const album = element('button', button + 'background:#fff;color:#111;', words.album);
    const input = element('input', 'display:none;');
    input.type = 'file';
    input.accept = 'image/*';
    bottom.append(message, album, input);
    page.append(video, frame, top, bottom);

    let stream, timer, over = false;
    const finish = (text) => {
      if (over) return;
      over = true;
      open = false;
      clearTimeout(timer);
      stream?.getTracks().forEach((track) => track.stop());
      removeEventListener('popstate', leave);
      removeEventListener('keydown', key, true);
      page.remove();
      before?.focus?.();
      done(text);
    };
    const leave = () => finish(null);
    const key = (event) => {
      event.stopPropagation(); // The app behind must not get them.
      if (event.key === 'Escape') finish(null);
      if (event.key !== 'Tab') return;
      event.preventDefault();
      (document.activeElement === close ? album : close).focus();
    };
    close.onclick = leave;
    album.onclick = () => input.click();
    input.onchange = async () => {
      const [file] = input.files;
      input.value = '';
      if (!file) return;
      const text = await readFile(file).catch(() => null);
      if (text) finish(text); else message.textContent = words.nothing;
    };
    addEventListener('popstate', leave);
    addEventListener('keydown', key, true);
    document.body.append(page);
    close.focus();

    (async () => {
      try {
        const camera = navigator.mediaDevices.getUserMedia({
          audio: false, video: { facingMode: 'environment', width: { ideal: 1280 }, height: { ideal: 720 } },
        });
        // Closed while the phone was still asking: switch the camera off again.
        camera.then((s) => { if (over) s.getTracks().forEach((track) => track.stop()); }, () => {});
        stream = await camera;
        if (over) return;
        video.srcObject = stream;
        await video.play();
        const jsQR = await loadReader();
        const canvas = document.createElement('canvas');
        const look = () => {
          if (over) return;
          if (video.videoWidth) {
            const text = read(jsQR, canvas, video, video.videoWidth, video.videoHeight, SIDE);
            if (text) return finish(text);
          }
          timer = setTimeout(look, 150);
        };
        look();
      } catch {
        if (!over) { frame.style.display = 'none'; message.textContent = words.noCamera; }
      }
    })();
  });

  // Phones open their share sheet, which can also save. Others download it.
  // False when it was closed again.
  const share = async (bytes, name) => {
    const file = new File([bytes], name, { type: 'image/png' });
    const phone = matchMedia('(pointer: coarse)').matches;
    if (phone && navigator.canShare?.({ files: [file] })) {
      try {
        await navigator.share({ files: [file] });
        return true;
      } catch (error) {
        if (error.name === 'AbortError') return false;
      }
    }
    const link = document.createElement('a');
    link.href = URL.createObjectURL(file);
    link.download = name;
    document.body.append(link);
    link.click();
    link.remove();
    setTimeout(() => URL.revokeObjectURL(link.href), 60000);
    return true;
  };

  window.campusConnectQr = { scan, share, readFile };
})();
