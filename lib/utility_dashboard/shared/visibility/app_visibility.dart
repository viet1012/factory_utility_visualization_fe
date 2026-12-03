/// Trang thai hien thi cua app. Ban web nghe `visibilitychange`; VM test /
/// desktop dung ban stub (luon hien) de code dung chung van bien dich.
library;

export 'app_visibility_stub.dart'
    if (dart.library.js_interop) 'app_visibility_web.dart';
