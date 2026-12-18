/* MYAMANAH Firebase bridge — loads Firebase Web SDK v10 modular on demand and
   exposes window.myamanahFirebase JSON-result async functions for login, SMS
   OTP, FCM push OTP, email verification and phone linking. Every function
   resolves to a JSON string: {ok:true, ...} or {ok:false, error, message}. */
(function () {
  'use strict';

  var SDK_VERSION = '10.13.0';
  var config = null;
  var sdkPromise = null;
  var svc = null;
  var phoneConfirmation = null;
  var recaptchaVerifier = null;
  var messagingSvc = null;
  var messagingPromise = null;
  var foregroundAttached = false;

  function loadSdk() {
    if (sdkPromise) return sdkPromise;
    sdkPromise = Promise.all([
      import('https://www.gstatic.com/firebasejs/' + SDK_VERSION + '/firebase-app.js'),
      import('https://www.gstatic.com/firebasejs/' + SDK_VERSION + '/firebase-auth.js')
    ]).then(function (mods) {
      return { app: mods[0], auth: mods[1] };
    }).catch(function (error) {
      sdkPromise = null;
      throw error;
    });
    return sdkPromise;
  }

  function ensureAuth() {
    if (!config || !config.apiKey || !config.authDomain || !config.projectId) {
      return Promise.reject(makeError('unconfigured', 'Firebase belum dikonfigurasi.'));
    }
    if (svc) return Promise.resolve(svc);
    return loadSdk().then(function (mods) {
      if (!svc) {
        var app = mods.app.getApps().length
          ? mods.app.getApp()
          : mods.app.initializeApp({
              apiKey: config.apiKey,
              authDomain: config.authDomain,
              projectId: config.projectId,
              appId: config.appId || undefined,
              messagingSenderId: config.messagingSenderId || undefined,
              measurementId: config.measurementId || undefined
            });
        var auth = mods.auth.getAuth(app);
        auth.languageCode = 'ms';
        svc = { mods: mods, app: app, auth: auth };
      }
      return svc;
    }).catch(function (error) {
      if (error && error.__fbCode) throw error;
      throw makeError('sdk-unavailable', 'SDK Firebase tidak dapat dimuatkan.');
    });
  }

  function makeError(code, message) {
    var err = new Error(message || code);
    err.__fbCode = code || 'unknown';
    return err;
  }

  function normalizeError(error) {
    if (!error) return { ok: false, error: 'unknown', message: 'Ralat tidak diketahui.' };
    var code = error.__fbCode || error.code || 'unknown';
    code = String(code).replace(/^auth\//, '');
    return { ok: false, error: code, message: error.message || String(error) };
  }

  function userInfo(user) {
    return {
      ok: true,
      uid: user.uid,
      email: user.email || '',
      emailVerified: !!user.emailVerified,
      phoneNumber: user.phoneNumber || '',
      displayName: user.displayName || ''
    };
  }

  function tokenInfo(user) {
    return user.getIdToken(true).then(function (token) {
      var info = userInfo(user);
      info.idToken = token;
      return info;
    });
  }

  function finish(promise) {
    return promise.then(function (value) {
      return JSON.stringify(value);
    }).catch(function (error) {
      return JSON.stringify(normalizeError(error));
    });
  }

  function ensureRecaptcha(s) {
    var container = document.getElementById('myamanah-recaptcha');
    if (!container) {
      container = document.createElement('div');
      container.id = 'myamanah-recaptcha';
      container.style.display = 'none';
      document.body.appendChild(container);
    }
    if (recaptchaVerifier) {
      try { recaptchaVerifier.clear(); } catch (e) {}
      recaptchaVerifier = null;
    }
    container.innerHTML = '';
    recaptchaVerifier = new s.mods.auth.RecaptchaVerifier(s.auth, container, {
      size: 'invisible'
    });
    return recaptchaVerifier;
  }

  function requireUser(s) {
    if (!s.auth.currentUser) throw makeError('no-current-user', 'Tiada pengguna Firebase yang log masuk.');
    return s.auth.currentUser;
  }

  function configure(cfg) {
    try {
      if (typeof cfg === 'string') cfg = JSON.parse(cfg);
      config = cfg || null;
      svc = null;
      messagingSvc = null;
      messagingPromise = null;
      foregroundAttached = false;
      return Promise.resolve(JSON.stringify({ ok: true }));
    } catch (error) {
      return Promise.resolve(JSON.stringify(normalizeError(error)));
    }
  }

  function signInEmail(email, password) {
    return finish(ensureAuth().then(function (s) {
      return s.mods.auth.signInWithEmailAndPassword(s.auth, String(email || '').trim(), String(password || ''));
    }).then(tokenInfo));
  }

  function createEmailAccount(email, password) {
    return finish(ensureAuth().then(function (s) {
      return s.mods.auth.createUserWithEmailAndPassword(s.auth, String(email || '').trim(), String(password || ''));
    }).then(function (cred) {
      return s_mods().auth.sendEmailVerification(cred.user).catch(function () {
        return null;
      }).then(function () {
        return tokenInfo(cred.user);
      });
    }));
  }

  // createEmailAccount references ensureAuth twice; keep a helper for the loaded modules.
  function s_mods() {
    if (!svc) throw makeError('unconfigured', 'Firebase belum dikonfigurasi.');
    return svc.mods;
  }

  function sendVerificationEmail() {
    return finish(ensureAuth().then(function (s) {
      var user = requireUser(s);
      return s.mods.auth.sendEmailVerification(user).then(function () { return { ok: true, sent: true }; });
    }));
  }

  function updateEmailAndVerify(email) {
    return finish(ensureAuth().then(function (s) {
      var user = requireUser(s);
      var next = String(email || '').trim();
      if (!next || next === (user.email || '')) {
        return s.mods.auth.sendEmailVerification(user).then(function () {
          return tokenInfo(user);
        });
      }
      return s.mods.auth.updateEmail(user, next).then(function () {
        return s.mods.auth.sendEmailVerification(user);
      }).then(function () {
        return tokenInfo(user);
      });
    }));
  }

  function sendPasswordReset(email) {
    return finish(ensureAuth().then(function (s) {
      return s.mods.auth.sendPasswordResetEmail(s.auth, String(email || '').trim()).then(function () {
        return { ok: true, sent: true };
      });
    }));
  }

  function signInGoogleCredential(idToken) {
    return finish(ensureAuth().then(function (s) {
      var credential = s.mods.auth.GoogleAuthProvider.credential(String(idToken || ''));
      return s.mods.auth.signInWithCredential(s.auth, credential);
    }).then(function (cred) {
      return tokenInfo(cred.user);
    }));
  }

  function signInGooglePopup() {
    return finish(ensureAuth().then(function (s) {
      var provider = new s.mods.auth.GoogleAuthProvider();
      provider.setCustomParameters({ prompt: 'select_account' });
      return s.mods.auth.signInWithPopup(s.auth, provider);
    }).then(function (cred) {
      return tokenInfo(cred.user);
    }));
  }

  function sendPhoneOtp(phoneE164) {
    return finish(ensureAuth().then(function (s) {
      var verifier = ensureRecaptcha(s);
      return s.mods.auth.signInWithPhoneNumber(s.auth, String(phoneE164 || ''), verifier);
    }).then(function (confirmation) {
      phoneConfirmation = confirmation;
      return { ok: true, sent: true };
    }));
  }

  function linkPhoneOtp(phoneE164) {
    return finish(ensureAuth().then(function (s) {
      var user = requireUser(s);
      var verifier = ensureRecaptcha(s);
      var unlink = user.phoneNumber
        ? s.mods.auth.unlink(user, s.mods.auth.PhoneAuthProvider.PROVIDER_ID).catch(function () { return null; })
        : Promise.resolve(null);
      return unlink.then(function () {
        return s.mods.auth.linkWithPhoneNumber(user, String(phoneE164 || ''), verifier);
      });
    }).then(function (confirmation) {
      phoneConfirmation = confirmation;
      return { ok: true, sent: true };
    }));
  }

  function verifyPhoneOtp(code) {
    return finish(ensureAuth().then(function (s) {
      if (!phoneConfirmation) throw makeError('no-otp', 'Tiada kod SMS yang sedang menunggu.');
      return phoneConfirmation.confirm(String(code || '').trim()).then(function (cred) {
        phoneConfirmation = null;
        var user = cred && cred.user ? cred.user : s.auth.currentUser;
        return tokenInfo(user);
      });
    }));
  }

  function pushConfig() {
    return {
      apiKey: config.apiKey,
      authDomain: config.authDomain,
      projectId: config.projectId,
      appId: config.appId || undefined,
      messagingSenderId: config.messagingSenderId,
      measurementId: config.measurementId || undefined
    };
  }

  function base64Url(text) {
    var bytes = new TextEncoder().encode(text);
    var binary = '';
    for (var i = 0; i < bytes.length; i++) {
      binary += String.fromCharCode(bytes[i]);
    }
    return btoa(binary).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
  }

  function ensureMessaging() {
    return ensureAuth().then(function (s) {
      if (messagingSvc) return messagingSvc;
      if (!messagingPromise) {
        messagingPromise = import('https://www.gstatic.com/firebasejs/' + SDK_VERSION + '/firebase-messaging.js')
          .then(function (mods) {
            messagingSvc = { mods: mods, messaging: mods.getMessaging(s.app) };
            return messagingSvc;
          })
          .catch(function (error) {
            messagingPromise = null;
            throw makeError('sdk-unavailable', 'SDK Firebase Messaging tidak dapat dimuatkan.');
          });
      }
      return messagingPromise;
    });
  }

  function attachForeground(m) {
    if (foregroundAttached) return;
    foregroundAttached = true;
    m.mods.onMessage(m.messaging, function (payload) {
      var data = (payload && payload.data) || {};
      var title = data.title || 'MYAMANAH';
      var body = data.body || (data.code ? ('Kod OTP anda ialah ' + data.code) : '');
      var note = {
        title: title,
        body: body,
        code: data.code || '',
        type: data.type || '',
        at: Date.now()
      };
      window.__myamanahLastPush = note;
      try {
        window.dispatchEvent(new CustomEvent('myamanah-push', { detail: note }));
      } catch (e) {}
      try {
        if (Notification.permission === 'granted') {
          new Notification(title, {
            body: body,
            icon: '/icons/Icon-192-amanah.png?v=20261218',
            badge: '/favicon-48.png?v=20261218',
            tag: 'myamanah-otp',
            data: data
          });
        }
      } catch (e) {}
    });
  }

  function getPushToken() {
    if (!config || !config.apiKey || !config.projectId || !config.messagingSenderId) {
      return finish(Promise.reject(makeError('unconfigured', 'Firebase Messaging belum dikonfigurasi.')));
    }
    if (typeof Notification === 'undefined' || !('serviceWorker' in navigator)) {
      return finish(Promise.reject(makeError('push-unsupported', 'Pelayar ini tidak menyokong notifikasi push.')));
    }
    var vapidKey = String(config.vapidKey || '').trim();
    if (!vapidKey) {
      return finish(Promise.reject(makeError('vapid-missing', 'Kunci VAPID FCM belum ditetapkan dalam Tetapan Sistem.')));
    }
    var permissionPromise = Notification.permission === 'granted'
      ? Promise.resolve('granted')
      : Notification.requestPermission();
    return finish(ensureMessaging().then(function (m) {
      return permissionPromise.then(function (permission) {
        if (permission !== 'granted') {
          throw makeError('permission-denied', 'Kebenaran notifikasi push tidak diberikan. Sila benarkan notifikasi untuk laman ini.');
        }
        var swUrl = '/firebase-messaging-sw.js?cfg=' + base64Url(JSON.stringify(pushConfig()));
        return navigator.serviceWorker.register(swUrl, { scope: '/firebase-push/' }).then(function (registration) {
          return m.mods.getToken(m.messaging, {
            vapidKey: vapidKey,
            serviceWorkerRegistration: registration
          });
        });
      }).then(function (token) {
        if (!token) throw makeError('token-unavailable', 'Token FCM tidak dapat dijana.');
        attachForeground(m);
        return { ok: true, token: token };
      });
    }));
  }

  function lastPush() {
    return Promise.resolve(JSON.stringify({
      ok: true,
      push: window.__myamanahLastPush || null
    }));
  }

  function reloadAndGetToken() {
    return finish(ensureAuth().then(function (s) {
      var user = requireUser(s);
      return user.reload().then(function () { return tokenInfo(user); });
    }));
  }

  function currentUserInfo() {
    return finish(ensureAuth().then(function (s) {
      var user = s.auth.currentUser;
      if (!user) return { ok: true, signedIn: false };
      return tokenInfo(user).then(function (info) {
        info.signedIn = true;
        return info;
      });
    }));
  }

  function signOut() {
    return finish(ensureAuth().then(function (s) {
      phoneConfirmation = null;
      return s.mods.auth.signOut(s.auth).then(function () { return { ok: true }; });
    }));
  }

  window.myamanahFirebase = {
    configure: configure,
    signInEmail: signInEmail,
    createEmailAccount: createEmailAccount,
    sendVerificationEmail: sendVerificationEmail,
    updateEmailAndVerify: updateEmailAndVerify,
    sendPasswordReset: sendPasswordReset,
    signInGoogleCredential: signInGoogleCredential,
    signInGooglePopup: signInGooglePopup,
    sendPhoneOtp: sendPhoneOtp,
    linkPhoneOtp: linkPhoneOtp,
    verifyPhoneOtp: verifyPhoneOtp,
    getPushToken: getPushToken,
    lastPush: lastPush,
    reloadAndGetToken: reloadAndGetToken,
    currentUserInfo: currentUserInfo,
    signOut: signOut
  };
})();
