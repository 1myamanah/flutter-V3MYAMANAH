/* MYAMANAH Google Identity bridge — opens Google's account chooser for Gmail
   accounts already signed in on the device. Exposes window.myamanahGoogle.pickAccount(clientId)
   which resolves to a JSON string: {ok:true, credential} or {ok:false, error}. */
(function () {
  'use strict';

  function loadScript() {
    return new Promise(function (resolve, reject) {
      if (window.google && window.google.accounts && window.google.accounts.id) {
        resolve();
        return;
      }
      var existing = document.querySelector('script[data-gsi]');
      if (!existing) {
        existing = document.createElement('script');
        existing.src = 'https://accounts.google.com/gsi/client';
        existing.async = true;
        existing.defer = true;
        existing.setAttribute('data-gsi', '1');
        document.head.appendChild(existing);
      }
      var tries = 0;
      var timer = setInterval(function () {
        if (window.google && window.google.accounts && window.google.accounts.id) {
          clearInterval(timer);
          resolve();
        } else if (++tries > 120) {
          clearInterval(timer);
          reject(new Error('unavailable'));
        }
      }, 100);
    });
  }

  function pickAccount(clientId) {
    if (!clientId) {
      return Promise.resolve(JSON.stringify({ ok: false, error: 'unconfigured' }));
    }
    return loadScript()
      .then(function () {
        return new Promise(function (resolve) {
          var settled = false;
          function finish(payload) {
            if (settled) return;
            settled = true;
            resolve(JSON.stringify(payload));
          }
          try {
            window.google.accounts.id.initialize({
              client_id: clientId,
              auto_select: false,
              cancel_on_tap_outside: true,
              callback: function (response) {
                if (response && response.credential) {
                  finish({ ok: true, credential: response.credential });
                } else {
                  finish({ ok: false, error: 'cancelled' });
                }
              }
            });
            window.google.accounts.id.prompt(function (notification) {
              if (!notification) return;
              if (notification.isNotDisplayed && notification.isNotDisplayed()) {
                finish({ ok: false, error: 'unavailable', reason: notification.getNotDisplayedReason && notification.getNotDisplayedReason() });
              } else if (notification.isSkippedMoment && notification.isSkippedMoment()) {
                var reason = notification.getSkippedReason && notification.getSkippedReason();
                if (reason === 'user_cancel' || reason === 'tap_outside') {
                  finish({ ok: false, error: 'cancelled' });
                }
              }
            });
            setTimeout(function () { finish({ ok: false, error: 'timeout' }); }, 60000);
          } catch (error) {
            finish({ ok: false, error: 'engine', detail: String(error && error.message ? error.message : error) });
          }
        });
      })
      .catch(function (error) {
        return JSON.stringify({ ok: false, error: 'unavailable', detail: String(error && error.message ? error.message : error) });
      });
  }

  window.myamanahGoogle = { pickAccount: pickAccount };
})();
