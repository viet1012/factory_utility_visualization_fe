/// Tai file ve may (chi web). Ban web dung `dart:js_interop`, chi bien dich
/// duoc tren web -> chon bang conditional import de VM test / desktop van
/// bien dich (ban stub nem UnsupportedError).
library;

export 'file_download_stub.dart'
    if (dart.library.js_interop) 'file_download_web.dart';
