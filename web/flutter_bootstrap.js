{{flutter_js}}
{{flutter_build_config}}

// Boot DUY NHAT cua app (index.html khong goi loader nua): truoc day ca
// flutter_bootstrap.js mac dinh (_flutter.loader.load) lan index.html
// (loadEntrypoint) cung boot -> main.dart.js tai / khoi tao 2 lan.
(function () {
  _flutter.loader.load({
    // index.html go service worker -> khong dang ky lai
    config: {
      // CanvasKit tu server noi bo (khong tai tu CDN gstatic)
      canvasKitBaseUrl: 'http://192.168.122.15:8381/',
    },
    onEntrypointLoaded: async function (engineInitializer) {
      var appRunner = await engineInitializer.initializeEngine();
      await appRunner.runApp();
    },
  });
})();
