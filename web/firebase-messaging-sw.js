'use strict';

importScripts('https://www.gstatic.com/firebasejs/10.13.0/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/10.13.0/firebase-messaging-compat.js');

function readConfig() {
  try {
    var params = new URLSearchParams(self.location.search);
    var raw = params.get('cfg') || '';
    if (!raw) return null;
    var base64 = raw.replace(/-/g, '+').replace(/_/g, '/');
    while (base64.length % 4) base64 += '=';
    var binary = atob(base64);
    var bytes = new Uint8Array(binary.length);
    for (var i = 0; i < binary.length; i++) {
      bytes[i] = binary.charCodeAt(i);
    }
    return JSON.parse(new TextDecoder().decode(bytes));
  } catch (error) {
    return null;
  }
}

(function initMessaging() {
  var cfg = readConfig();
  if (!cfg || !cfg.projectId || !cfg.messagingSenderId) return;
  firebase.initializeApp({
    apiKey: cfg.apiKey,
    authDomain: cfg.authDomain,
    projectId: cfg.projectId,
    appId: cfg.appId,
    messagingSenderId: cfg.messagingSenderId,
    measurementId: cfg.measurementId
  });
  var messaging = firebase.messaging();
  messaging.onBackgroundMessage(function (payload) {
    var data = (payload && payload.data) || {};
    var title = data.title || 'MYAMANAH';
    var body = data.body || (data.code ? ('Kod OTP anda ialah ' + data.code) : '');
    return self.registration.showNotification(title, {
      body: body,
      icon: '/icons/Icon-192-amanah.png?v=20261218',
      badge: '/favicon-48.png?v=20261218',
      tag: 'myamanah-otp',
      renotify: true,
      requireInteraction: true,
      data: data
    });
  });
})();

self.addEventListener('notificationclick', function (event) {
  event.notification.close();
  event.waitUntil(
    self.clients.matchAll({ type: 'window', includeUncontrolled: true }).then(function (list) {
      for (var i = 0; i < list.length; i++) {
        var client = list[i];
        if ('focus' in client) return client.focus();
      }
      if (self.clients.openWindow) return self.clients.openWindow('/');
    })
  );
});
