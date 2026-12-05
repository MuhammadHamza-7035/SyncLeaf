import 'package:cloud_firestore/cloud_firestore.dart';

/// Marks a value that the Firestore writer must turn into
/// `FieldValue.serverTimestamp()`.
///
/// Keeping the sentinel local means [SyncService] has no Firebase dependency
/// and tests can inspect exactly what would be written.
class ServerTimestamp {
  const ServerTimestamp();
}

const ServerTimestamp serverTimestamp = ServerTimestamp();

/// The signed-in user may not write this document any more, for example
/// because they were removed from a team.
class SyncPermissionDeniedException implements Exception {
  const SyncPermissionDeniedException([
    this.message = 'You do not have permission to sync this item.',
  ]);

  final String message;

  @override
  String toString() => message;
}

/// The document the update targets does not exist in the cloud.
class SyncDocumentNotFoundException implements Exception {
  const SyncDocumentNotFoundException([
    this.message = 'The cloud document does not exist.',
  ]);

  final String message;

  @override
  String toString() => message;
}

/// The small slice of Firestore that the sync upload needs.
///
/// Tests replace this with a fake that records every write.
abstract class SyncWriter {
  Future<void> setDocument(
    String path,
    Map<String, Object?> data, {
    bool merge = false,
  });

  Future<void> updateDocument(String path, Map<String, Object?> data);

  Future<void> deleteDocument(String path);

  Future<List<String>> listDocumentIds(String collectionPath);

  Future<List<String>> queryDocumentIds(
    String collectionPath,
    String field,
    Object? value,
  );
}

class FirestoreSyncWriter implements SyncWriter {
  FirestoreSyncWriter({this._firestore});

  final FirebaseFirestore? _firestore;

  FirebaseFirestore get _instance => _firestore ?? FirebaseFirestore.instance;

  @override
  Future<void> setDocument(
    String path,
    Map<String, Object?> data, {
    bool merge = false,
  }) {
    return _run(
      () => _instance.doc(path).set(_encode(data), SetOptions(merge: merge)),
    );
  }

  @override
  Future<void> updateDocument(String path, Map<String, Object?> data) {
    return _run(() => _instance.doc(path).update(_encode(data)));
  }

  @override
  Future<void> deleteDocument(String path) {
    return _run(() => _instance.doc(path).delete());
  }

  @override
  Future<List<String>> listDocumentIds(String collectionPath) async {
    final snapshot = await _run(
      () => _instance.collection(collectionPath).get(),
    );
    return [for (final document in snapshot.docs) document.id];
  }

  @override
  Future<List<String>> queryDocumentIds(
    String collectionPath,
    String field,
    Object? value,
  ) async {
    final snapshot = await _run(
      () => _instance
          .collection(collectionPath)
          .where(field, isEqualTo: value)
          .get(),
    );
    return [for (final document in snapshot.docs) document.id];
  }

  Map<String, Object?> _encode(Map<String, Object?> data) => {
    for (final entry in data.entries)
      entry.key: entry.value is ServerTimestamp
          ? FieldValue.serverTimestamp()
          : entry.value,
  };

  Future<T> _run<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on FirebaseException catch (error) {
      if (error.code == 'permission-denied') {
        throw SyncPermissionDeniedException(
          error.message ?? 'You do not have permission to sync this item.',
        );
      }
      if (error.code == 'not-found') {
        throw const SyncDocumentNotFoundException();
      }
      rethrow;
    }
  }
}
