/// localStorage cua trinh duyet (web); VM test / desktop dung ban luu trong
/// bo nho de code dung chung van bien dich.
library;

export 'web_storage_stub.dart'
    if (dart.library.js_interop) 'web_storage_web.dart';
