{{flutter_js}}
{{flutter_build_config}}

_flutter.loader.load({
  config: {
    // Force CanvasKit to load from the locally bundled copy instead of the
    // gstatic CDN. Without this, the CDN fetch is blocked by the
    // Cross-Origin-Embedder-Policy header that enables SharedArrayBuffer.
    canvasKitBaseUrl: "canvaskit/",
  },
});
