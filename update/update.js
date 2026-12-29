// Tells the app when a newer version has been published. tool/stamp_web_build.mjs
// writes the version into index.html and build.json; without it nothing is checked.
(() => {
  const running = document.querySelector('meta[name="campus-build"]')?.content;
  let latest = null;
  window.campusConnectUpdate = {
    async available() {
      if (!running) return false;
      const response = await fetch('build.json', { cache: 'no-store' });
      if (!response.ok) return false;
      latest = await response.json();
      return typeof latest.build === 'string' && latest.build !== running;
    },
    async restart() {
      // Icons and similar files keep their names, so replace the browser's copies.
      await Promise.allSettled((latest?.files ?? []).map(
        (file) => fetch(file, { cache: 'reload', signal: AbortSignal.timeout(5000) })));
      location.reload();
    },
  };
})();
