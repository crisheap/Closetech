import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

class StorageService {
  late Directory base;
  static const _uuid = Uuid();

  Future<void> init() async {
    base = await getApplicationDocumentsDirectory();
  }

  String path(String fileName) => '${base.path}/$fileName';

  Future<Map<String, dynamic>> readJson(String name) async {
    try {
      final f = File(path(name));
      if (!await f.exists()) return {};
      final txt = await f.readAsString();
      if (txt.trim().isEmpty) return {};
      return Map<String, dynamic>.from(jsonDecode(txt) as Map);
    } catch (_) {
      return {};
    }
  }

  Future<void> writeJson(String name, Map<String, dynamic> data) async {
    await File(path(name)).writeAsString(jsonEncode(data), flush: true);
  }

  Future<String> saveImage(String uid, Uint8List bytes, {String ext = 'jpg'}) async {
    final name = '${uid}_${_uuid.v4()}.$ext';
    await File(path(name)).writeAsBytes(bytes, flush: true);
    return name;
  }

  Future<Uint8List?> readImage(String? fileName) async {
    if (fileName == null) return null;
    try {
      final f = File(path(fileName));
      if (!await f.exists()) return null;
      return await f.readAsBytes();
    } catch (_) {
      return null;
    }
  }

  Future<void> deleteImage(String? fileName) async {
    if (fileName == null) return;
    try {
      final f = File(path(fileName));
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }

  Future<void> deleteFile(String fileName) => deleteImage(fileName);

  Future<void> deleteUserFiles(String uid) async {
    try {
      for (final e in base.listSync()) {
        final n = e.path.split(Platform.pathSeparator).last;
        if (n.startsWith('${uid}_') || n == 'data_$uid.json') {
          await e.delete();
        }
      }
    } catch (_) {}
  }
}
