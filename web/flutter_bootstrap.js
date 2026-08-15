{{flutter_js}}
{{flutter_build_config}}

// Bump on every deploy. Flutter always emits the same filenames, so a version
// query is the only way to get past browsers that already cached the old app
// with a long-lived Cache-Control.
var DENGSAZI_BUILD = '20260730c';

// No service worker on purpose: iOS Safari clings to its cached copy and users
// keep running an old build long after a deploy. Also clear anything a previous
// version of this app already registered.
if ('serviceWorker' in navigator) {
  navigator.serviceWorker
    .getRegistrations()
    .then(function (regs) {
      regs.forEach(function (reg) {
        reg.unregister();
      });
    })
    .catch(function () {});
}
if (window.caches && caches.keys) {
  caches
    .keys()
    .then(function (keys) {
      keys.forEach(function (k) {
        caches.delete(k);
      });
    })
    .catch(function () {});
}

if (_flutter.buildConfig && _flutter.buildConfig.builds) {
  _flutter.buildConfig.builds.forEach(function (b) {
    if (b.mainJsPath && b.mainJsPath.indexOf('?') === -1) {
      b.mainJsPath += '?v=' + DENGSAZI_BUILD;
    }
  });
}

_flutter.loader.load();
