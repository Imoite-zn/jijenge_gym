import 'dart:js_interop';

@JS('jijengeViewer')
external void _jijengeViewer(JSString kind, JSString json);

/// Calls into `viewer.js`, which web/index.html loads.
void sendToPage(String kind, String json) =>
    _jijengeViewer(kind.toJS, json.toJS);
