import 'backup_picker_stub.dart'
    if (dart.library.js_interop) 'backup_picker_web.dart'
    as impl;

Future<String?> pickBackupJsonText() => impl.pickBackupJsonTextImpl();
