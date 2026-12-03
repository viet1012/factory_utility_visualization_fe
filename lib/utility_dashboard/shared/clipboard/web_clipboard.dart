/// Copy vao clipboard. Ban web co fallback `execCommand` cho HTTP qua IP LAN;
/// VM test / desktop dung `Clipboard.setData` thuong.
library;

export 'web_clipboard_stub.dart'
    if (dart.library.js_interop) 'web_clipboard_web.dart';
