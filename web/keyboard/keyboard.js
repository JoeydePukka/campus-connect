// iPhones and iPads push the whole page up to show a text field above the
// keyboard. The app makes room for the keyboard itself, so with both, the field
// leaves the top of the screen. Flutter tries to prevent the push; it does not
// always work, for example when the field sits where the keyboard appears. This
// puts the page back.
(() => {
  const view = window.visualViewport;
  const { userAgent, platform, maxTouchPoints } = navigator;
  // iPads call themselves Macs, which have no touch screen.
  const apple = /iPhone|iPad|iPod/.test(userAgent) || (platform === 'MacIntel' && maxTouchPoints > 1);
  if (!view || !apple) return;
  const putBack = () => {
    if (view.scale > 1.01) return; // Someone zoomed in to read, and moves around.
    if (window.scrollY > 0 || view.offsetTop > 0) window.scrollTo(0, 0);
  };
  window.addEventListener('scroll', putBack);
  view.addEventListener('scroll', putBack);
  view.addEventListener('resize', putBack);
  // Not every push is announced, and the keyboard takes a moment to open.
  const soon = () => { for (const ms of [50, 150, 300, 500, 800]) setTimeout(putBack, ms); };
  document.addEventListener('focusin', soon);
  document.addEventListener('focusout', soon);
})();
