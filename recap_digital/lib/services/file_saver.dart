import 'file_saver_stub.dart'
    if (dart.library.io) 'file_saver_io.dart'
    if (dart.library.js_interop) 'file_saver_web.dart'
    as impl;

Future<String> saveAndShareExcelBytes(List<int> bytes, String filename) {
  return impl.saveBytesImpl(
    bytes,
    filename,
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  );
}

Future<String> saveAndShareJsonBytes(List<int> bytes, String filename) {
  return impl.saveBytesImpl(bytes, filename, 'application/json');
}
