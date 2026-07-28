import 'dart:io';

import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:patram/core/security/secure_storage.dart';
import 'package:patram/features/settings/domain/repositories/settings_repositories.dart';
import 'package:shared_preferences/shared_preferences.dart';

final class PlatformEraseAllDataRepository implements EraseAllDataRepository {
  const PlatformEraseAllDataRepository(this._secureStorage);

  final SecureStorage _secureStorage;

  @override
  Future<void> eraseAll() async {
    await _secureStorage.eraseAll();
    await SharedPreferencesAsync().clear();
    final support = await getApplicationSupportDirectory();
    for (final name in const ['library', 'ocr_edits']) {
      final target = Directory(path.join(support.path, name));
      if (await target.exists()) {
        final resolvedSupport = path.canonicalize(support.path);
        final resolvedTarget = path.canonicalize(target.path);
        if (!path.isWithin(resolvedSupport, resolvedTarget) ||
            path.basename(resolvedTarget) != name) {
          throw StateError('Refusing to erase an unsafe application path.');
        }
        await target.delete(recursive: true);
      }
    }
  }
}
