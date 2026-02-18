// ignore_for_file: avoid_web_libraries_in_flutter
// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:html' as html;
import 'dart:typed_data';

import 'package:flutter_application_1/core/utils/web_file_picker_stub.dart';

Future<PickedFileData?> pickImageFile() async {
  final input = html.FileUploadInputElement()..accept = 'image/*';
  input.click();

  await input.onChange.first;
  final file = input.files?.isNotEmpty == true ? input.files!.first : null;
  if (file == null) return null;

  final reader = html.FileReader();
  final completer = Completer<PickedFileData?>();

  reader.onError.first.then((_) {
    if (!completer.isCompleted) completer.complete(null);
  });

  reader.onLoadEnd.first.then((_) {
    try {
      final result = reader.result;
      if (result is! ByteBuffer) {
        completer.complete(null);
        return;
      }
      final bytes = Uint8List.view(result);
      completer.complete(
        PickedFileData(
          bytes: bytes,
          filename: file.name,
          mimeType: file.type,
        ),
      );
    } catch (_) {
      completer.complete(null);
    }
  });

  reader.readAsArrayBuffer(file);
  return completer.future;
}
