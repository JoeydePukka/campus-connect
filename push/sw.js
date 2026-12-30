// Shows notifications while Campus Connect is closed. It handles nothing else:
// its scope is this folder, so it never sits between the app and the network.
self.addEventListener('push', (event) => {
  let data = {};
  try { data = event.data.json(); } catch { /* Shown without details. */ }
  event.waitUntil(self.registration.showNotification('Campus Connect', {
    body: data.body || '',
    lang: data.lang || 'en',
    dir: 'auto',
    tag: data.tag || 'campus-connect',
    data: data.tag,
    renotify: true,
    icon: '../icons/Icon-192.png',
  }));
});

self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  const app = new URL('../', self.registration.scope).href;
  event.waitUntil((async () => {
    const pages = await self.clients.matchAll({ type: 'window', includeUncontrolled: true });
    const open = pages.find((page) => page.url.startsWith(app));
    // A mention leads to its comment. The app finds out which one by itself.
    const mention = event.notification.data === 'mention';
    if (open) {
      if (mention) open.postMessage('open-mention');
      return open.focus();
    }
    return self.clients.openWindow(`${app}#/home/notifications${mention ? '?open=mention' : ''}`);
  })());
});
