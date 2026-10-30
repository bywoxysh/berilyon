import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';

import 'user_files_service.dart';

class NativeUserFiles extends FileSelectorService {
  @override
  Future<void> save(String name, Uint8List bytes, String mime) async {
    final target = await getSaveLocation(suggestedName: safeName(name));
    if (target != null) {
      await XFile.fromData(
        bytes,
        name: safeName(name),
        mimeType: mime,
      ).saveTo(target.path);
    }
  }
}

UserFilesService createUserFilesService() => NativeUserFiles();
