// The browser side of phone notifications, used by push_device_web.dart.
(() => {
  const FOLDER = new URL('push/', document.baseURI).href;
  const current = async () => {
    const worker = await navigator.serviceWorker.getRegistration(FOLDER);
    return worker ? worker.pushManager.getSubscription() : null;
  };
  const describe = (s) => {
    const { endpoint, keys } = s.toJSON();
    return JSON.stringify({ endpoint, p256dh: keys.p256dh, auth: keys.auth });
  };
  const decode = (key) => Uint8Array.from(
    atob(key.replace(/-/g, '+').replace(/_/g, '/')), (c) => c.charCodeAt(0));

  // Sent by sw.js when a notification is tapped while the app is open.
  navigator.serviceWorker?.addEventListener('message', (event) => {
    if (event.data === 'open-mention') location.hash = '/home/notifications?open=mention';
  });
  navigator.serviceWorker?.startMessages();

  window.campusConnectPush = {
    // unsupported, install (iPhone: add to the home screen first), blocked, off or on
    async status() {
      const apple = /iPhone|iPad/.test(navigator.userAgent) ||
        (/Macintosh/.test(navigator.userAgent) && navigator.maxTouchPoints > 1);
      if (!('serviceWorker' in navigator && 'PushManager' in window && 'Notification' in window)) {
        return apple && !navigator.standalone ? 'install' : 'unsupported';
      }
      if (Notification.permission === 'denied') return 'blocked';
      return Notification.permission === 'granted' && await current() ? 'on' : 'off';
    },
    // Whether subscribing would ask nothing.
    async allowed() { return 'Notification' in window && Notification.permission === 'granted'; },
    // Must run directly after a tap, before anything else is awaited.
    async ask() { return (await Notification.requestPermission()) === 'granted'; },
    async subscribe(key) {
      const worker = await navigator.serviceWorker.register(`${FOLDER}sw.js`, { scope: FOLDER });
      for (let i = 0; !worker.active && i < 100; i++) await new Promise((r) => setTimeout(r, 100));
      const options = { userVisibleOnly: true, applicationServerKey: decode(key) };
      // Where the browser's service is blocked, some browsers never answer.
      return describe(await Promise.race([
        worker.pushManager.subscribe(options),
        new Promise((_, no) => setTimeout(() => no(new Error('push service did not answer')), 25000)),
      ]));
    },
    async existing() {
      const s = 'serviceWorker' in navigator && 'PushManager' in window ? await current() : null;
      return s ? describe(s) : '';
    },
    async unsubscribe() { await (await current())?.unsubscribe(); },
  };
})();
