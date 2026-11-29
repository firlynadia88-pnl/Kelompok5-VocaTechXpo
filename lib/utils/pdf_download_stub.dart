import 'dart:typed_data';

/// Fallback for platforms that do not use the browser download implementation.
Future<void> downloadPdfBytes(Uint8List bytes, String filename) async {
  throw UnsupportedError('Download langsung hanya tersedia pada Flutter Web.');
}
