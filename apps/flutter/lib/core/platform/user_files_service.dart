import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';

import '../network/api_problem.dart';

class SelectedFile {
  const SelectedFile(this.name, this.bytes);
  final String name;
  final Uint8List bytes;
}

abstract class UserFilesService {
  Future<SelectedFile?> pick();
  Future<void> save(String name, Uint8List bytes, String mime);
}

abstract class FileSelectorService implements UserFilesService {
  @override
  Future<SelectedFile?> pick() async {
    final file = await openFile();
    if (file == null) return null;
    final size = await file.length();
    if (size == 0) throw const ApiProblem(400, 'empty_file');
    if (size > 10485760) throw const ApiProblem(413, 'file_too_large');
    final bytes = await file.readAsBytes();
    if (bytes.length > 10485760) throw const ApiProblem(413, 'file_too_large');
    return SelectedFile(file.name, bytes);
  }

  String safeName(String name) =>
      name.replaceAll(RegExp(r'[\\/\x00-\x1f]'), '_');
}
