// The browser side of adding photos, used by photo_device_web.dart. Photos are
// redrawn smaller before they leave the device, which also drops the location
// and camera details. The server removes those again.
(() => {
  const SIDE = 1280, BYTES = 900000;

  const choose = (camera, several) => new Promise((done) => {
    const input = document.createElement('input');
    input.type = 'file';
    input.accept = 'image/*';
    input.multiple = several;
    if (camera) input.setAttribute('capture', 'environment');
    input.style.display = 'none';
    const finish = () => { input.remove(); done([...input.files]); };
    input.addEventListener('change', finish);
    input.addEventListener('cancel', finish);
    document.body.append(input); // Safari ignores inputs outside the page.
    input.click();
  });

  const shrink = async (file) => {
    const address = URL.createObjectURL(file);
    try {
      const image = new Image();
      image.src = address;
      await image.decode();
      const scale = Math.min(1, SIDE / Math.max(image.naturalWidth, image.naturalHeight));
      const canvas = document.createElement('canvas');
      canvas.width = Math.max(1, Math.round(image.naturalWidth * scale));
      canvas.height = Math.max(1, Math.round(image.naturalHeight * scale));
      const draw = canvas.getContext('2d');
      draw.fillStyle = '#fff'; // JPEG has no transparency.
      draw.fillRect(0, 0, canvas.width, canvas.height);
      draw.drawImage(image, 0, 0, canvas.width, canvas.height);
      for (const quality of [0.8, 0.6, 0.4]) {
        const blob = await new Promise((r) => canvas.toBlob(r, 'image/jpeg', quality));
        if (blob && blob.size <= BYTES) return new Uint8Array(await blob.arrayBuffer());
      }
      return null;
    } catch {
      return null; // A format this browser cannot open.
    } finally {
      URL.revokeObjectURL(address);
    }
  };

  window.campusConnectPhotos = {
    shrink,
    // Must run directly after a tap. Null stands for a photo that cannot be opened.
    async pick(camera, max) {
      const files = (await choose(camera, max > 1 && !camera)).slice(0, max);
      const photos = [];
      for (const file of files) photos.push(await shrink(file)); // One at a time saves memory.
      return photos;
    },
  };
})();
