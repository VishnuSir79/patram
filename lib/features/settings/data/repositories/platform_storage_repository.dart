import 'dart:io';

import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:patram/features/settings/domain/entities/app_settings.dart';
import 'package:patram/features/settings/domain/repositories/settings_repositories.dart';

final class PlatformStorageRepository implements StorageRepository {
  const PlatformStorageRepository();

  @override
  Future<StorageUsage> measure() async {
    final cache = await getApplicationCacheDirectory();
    final support = await getApplicationSupportDirectory();
    final library = Directory(path.join(support.path, 'library'));
    final cacheBytes = await _directorySize(cache);
    final documentBytes = await _directorySize(library);
    final supportBytes = await _directorySize(support);
    return StorageUsage(
      cacheBytes: cacheBytes,
      documentBytes: documentBytes,
      totalBytes: supportBytes + cacheBytes,
    );
  }

  @override
  Future<void> clearCache({required Set<String> retainedPaths}) async {
    final root = await getApplicationCacheDirectory();
    if (!await root.exists()) {
      return;
    }
    final canonicalRoot = path.canonicalize(root.path);
    final retained = retainedPaths.map(path.canonicalize).toSet();
    await for (final entity in root.list(recursive: true, followLinks: false)) {
      if (entity is! File) {
        continue;
      }
      final target = path.canonicalize(entity.path);
      if (!path.isWithin(canonicalRoot, target) || retained.contains(target)) {
        continue;
      }
      await entity.delete();
    }
    final directories = <Directory>[];
    await for (final entity in root.list(recursive: true, followLinks: false)) {
      if (entity is Directory) {
        directories.add(entity);
      }
    }
    directories.sort(
      (left, right) => right.path.length.compareTo(left.path.length),
    );
    for (final directory in directories) {
      if (await directory.list(followLinks: false).isEmpty) {
        await directory.delete();
      }
    }
  }
}

Future<int> _directorySize(Directory directory) async {
  if (!await directory.exists()) {
    return 0;
  }
  var bytes = 0;
  await for (final entity in directory.list(
    recursive: true,
    followLinks: false,
  )) {
    if (entity is File) {
      try {
        bytes += await entity.length();
      } on FileSystemException {
        // Files may legitimately disappear while cache measurement is running.
      }
    }
  }
  return bytes;
}
