import 'dart:js_interop';

@JS('jijengeSizes')
external void _jijengeSizes(JSString json);

/// Hands muscle sizes to `viewer.js`, which web/index.html loads.
void sendSizesToPage(String json) => _jijengeSizes(json.toJS);
