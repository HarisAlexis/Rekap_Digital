import 'dart:async';
import 'dart:js_interop';
import 'package:web/web.dart' as web;

Future<String?> pickBackupJsonTextImpl() {
  final completer = Completer<String?>();
  final input = web.document.createElement('input') as web.HTMLInputElement
    ..type = 'file'
    ..accept = '.json,application/json';

  input.onChange.listen((_) async {
    try {
      final files = input.files;
      if (files == null || files.length == 0) {
        if (!completer.isCompleted) completer.complete(null);
        return;
      }
      final file = files.item(0);
      if (file == null) {
        if (!completer.isCompleted) completer.complete(null);
        return;
      }
      final jsText = await file.text().toDart;
      if (!completer.isCompleted) {
        completer.complete(jsText.toDart);
      }
    } catch (e) {
      if (!completer.isCompleted) {
        completer.completeError(e);
      }
    }
  });

  input.click();
  return completer.future;
}
