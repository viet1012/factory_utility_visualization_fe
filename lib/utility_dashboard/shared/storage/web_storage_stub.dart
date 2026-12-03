/// Ngoai web (VM test, desktop): luu tam trong bo nho tien trinh.
final Map<String, String> _memory = {};

String? storageGet(String key) => _memory[key];

void storageSet(String key, String value) => _memory[key] = value;
