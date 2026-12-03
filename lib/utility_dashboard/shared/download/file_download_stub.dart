import 'dart:typed_data';

/// Ngoai web (VM test, desktop): khong co trinh duyet de tai file.
void downloadBytes({
  required Uint8List bytes,
  required String filename,
  required String mimeType,
}) {
  throw UnsupportedError('File download is only supported on the web.');
}
