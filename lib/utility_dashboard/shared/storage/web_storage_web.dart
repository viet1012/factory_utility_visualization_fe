import 'package:web/web.dart' as web;

String? storageGet(String key) => web.window.localStorage.getItem(key);

void storageSet(String key, String value) => web.window.localStorage.setItem(key, value);
