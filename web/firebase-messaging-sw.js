importScripts("https://www.gstatic.com/firebasejs/10.7.1/firebase-app-compat.js");
importScripts("https://www.gstatic.com/firebasejs/10.7.1/firebase-messaging-compat.js");

firebase.initializeApp({
  apiKey: 'AIzaSyBpX6V_I7fuBtjwTGfUhhbLT-mDgg4K6hg',
  appId: '1:965440046912:web:1c6e1459bc0465fa10dca5',
  messagingSenderId: '965440046912',
  projectId: 'watchy-ce045',
  authDomain: 'watchy-ce045.firebaseapp.com',
  storageBucket: 'watchy-ce045.firebasestorage.app',
  databaseURL: 'https://watchy-ce045-default-rtdb.firebaseio.com',
});

const messaging = firebase.messaging();

messaging.onBackgroundMessage((payload) => {
  console.log("[CALL-SW] Background message received:", payload);
  const data = payload.data || {};
  if (data.type === 'call-invite') {
    const caller = data.fromName || 'Someone';
    const kind = data.callType === 'video' ? 'Video Call' : 'Voice Call';
    return self.registration.showNotification(`Incoming ${kind}`, {
      body: `${caller} is calling you on Watchy`,
      icon: 'icons/Icon-192.png',
      tag: `watchy-call-${data.roomId || ''}`,
      requireInteraction: true,
      data: { roomId: data.roomId || '', callId: data.callId || '' },
      actions: [
        { action: 'accept', title: 'Open Room' },
        { action: 'dismiss', title: 'Dismiss' },
      ],
    });
  }
});

self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  if (event.action === 'dismiss') return;
  const roomId = event.notification.data && event.notification.data.roomId;
  const targetUrl = roomId ? `./#/room/${roomId}` : './';

  event.waitUntil(
    clients.matchAll({ type: 'window', includeUncontrolled: true }).then((windowClients) => {
      for (const client of windowClients) {
        if ('focus' in client) {
          return client.focus();
        }
      }
      if (clients.openWindow) {
        return clients.openWindow(targetUrl);
      }
    })
  );
});
