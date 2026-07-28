import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:patram/features/library/domain/entities/library_document.dart';
import 'package:patram/features/library/presentation/providers/library_provider.dart';

final trashControllerProvider =
    AsyncNotifierProvider<TrashController, List<LibraryDocument>>(
      TrashController.new,
    );

final class TrashController extends AsyncNotifier<List<LibraryDocument>> {
  @override
  Future<List<LibraryDocument>> build() {
    return ref.watch(libraryTrashRepositoryProvider).readTrash();
  }

  Future<void> restore(String documentId) async {
    final repository = ref.read(libraryTrashRepositoryProvider);
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      await repository.restore(documentId, DateTime.now());
      ref.invalidate(libraryControllerProvider);
      return repository.readTrash();
    });
  }

  Future<void> deletePermanently(String documentId) async {
    final repository = ref.read(libraryTrashRepositoryProvider);
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      await repository.deletePermanently(documentId);
      ref.invalidate(libraryControllerProvider);
      return repository.readTrash();
    });
  }
}
