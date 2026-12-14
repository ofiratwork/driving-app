{{flutter_js}}
{{flutter_build_config}}

// Load CanvasKit from the app's own files instead of the gstatic CDN, so the
// web build works offline and behind strict networks.
_flutter.loader.load({
  config: { canvasKitBaseUrl: "canvaskit/" },
});
