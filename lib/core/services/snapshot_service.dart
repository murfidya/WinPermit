/// Snapshot Service
///
/// Manages permission snapshots for undo functionality.

import 'dart:ffi';
import 'dart:io';
import 'package:ffi/ffi.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

import '../ffi/native_library.dart';
import '../ffi/winpermit_bindings.dart';
import '../models/permission_snapshot.dart';

/// Exception thrown when snapshot operations fail
class SnapshotException implements Exception {
  final String message;
  final WpErrorCode? errorCode;

  SnapshotException(this.message, [this.errorCode]);

  @override
  String toString() {
    if (errorCode != null) {
      return 'SnapshotException: $message (${errorCode!.message})';
    }
    return 'SnapshotException: $message';
  }
}

/// Service for managing permission snapshots
class SnapshotService {
  static SnapshotService? _instance;

  final List<_NativeSnapshotHandle> _activeSnapshots = [];
  final List<PermissionSnapshot> _history = [];
  String? _snapshotDirectory;

  SnapshotService._();

  /// Get the singleton instance
  static SnapshotService get instance {
    _instance ??= SnapshotService._();
    return _instance!;
  }

  /// Get the FFI bindings
  WinPermitBindings get _bindings => NativeLibrary.bindings;

  /// Get snapshot history
  List<PermissionSnapshot> get history => List.unmodifiable(_history);

  /// Get the snapshot storage directory
  Future<String> get snapshotDirectory async {
    if (_snapshotDirectory != null) return _snapshotDirectory!;

    final appDir = await getApplicationSupportDirectory();
    _snapshotDirectory = p.join(appDir.path, 'snapshots');

    // Ensure directory exists
    final dir = Directory(_snapshotDirectory!);
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }

    return _snapshotDirectory!;
  }

  /// Create a snapshot of current permissions
  Future<PermissionSnapshot> createSnapshot(
    String path, {
    String? description,
  }) async {
    final pathPtr = path.toNativeUtf16();
    final descPtr = description?.toNativeUtf16() ?? nullptr;
    final snapshotPtr = calloc<Pointer<WpSnapshot>>();

    try {
      final result = _bindings.createSnapshot(pathPtr, descPtr, snapshotPtr);
      final errorCode = WpErrorCode.fromValue(result);

      if (errorCode != WpErrorCode.success) {
        throw SnapshotException(
          'Failed to create snapshot for $path',
          errorCode,
        );
      }

      final nativeSnapshot = snapshotPtr.value;
      final snapshot = _convertToSnapshot(nativeSnapshot.ref, description);

      // Store handle for later restoration
      _activeSnapshots.add(_NativeSnapshotHandle(
        id: snapshot.id,
        pointer: nativeSnapshot,
      ));

      // Add to history
      _history.insert(0, snapshot);

      return snapshot;
    } finally {
      calloc.free(snapshotPtr);
      calloc.free(pathPtr);
      if (descPtr != nullptr) calloc.free(descPtr);
    }
  }

  /// Restore permissions from a snapshot (UNDO)
  Future<void> restoreSnapshot(String snapshotId) async {
    final handle = _activeSnapshots.firstWhere(
      (h) => h.id == snapshotId,
      orElse: () => throw SnapshotException('Snapshot not found: $snapshotId'),
    );

    final result = _bindings.restoreSnapshot(handle.pointer);
    final errorCode = WpErrorCode.fromValue(result);

    if (errorCode != WpErrorCode.success) {
      throw SnapshotException('Failed to restore snapshot', errorCode);
    }

    // Mark as restored in history
    final index = _history.indexWhere((s) => s.id == snapshotId);
    if (index != -1) {
      _history[index] = _history[index].copyWith(
        isRestored: true,
        restoredAt: DateTime.now(),
      );
    }
  }

  /// Save a snapshot to file for persistent storage
  Future<String> saveSnapshotToFile(String snapshotId) async {
    final handle = _activeSnapshots.firstWhere(
      (h) => h.id == snapshotId,
      orElse: () => throw SnapshotException('Snapshot not found: $snapshotId'),
    );

    final dir = await snapshotDirectory;
    final filePath = p.join(dir, '$snapshotId.wps');
    final filePathPtr = filePath.toNativeUtf16();

    try {
      final result = _bindings.saveSnapshotToFile(handle.pointer, filePathPtr);
      final errorCode = WpErrorCode.fromValue(result);

      if (errorCode != WpErrorCode.success) {
        throw SnapshotException('Failed to save snapshot to file', errorCode);
      }

      return filePath;
    } finally {
      calloc.free(filePathPtr);
    }
  }

  /// Load a snapshot from file
  Future<PermissionSnapshot> loadSnapshotFromFile(String filePath) async {
    final filePathPtr = filePath.toNativeUtf16();
    final snapshotPtr = calloc<Pointer<WpSnapshot>>();

    try {
      final result = _bindings.loadSnapshotFromFile(filePathPtr, snapshotPtr);
      final errorCode = WpErrorCode.fromValue(result);

      if (errorCode != WpErrorCode.success) {
        throw SnapshotException('Failed to load snapshot from file', errorCode);
      }

      final nativeSnapshot = snapshotPtr.value;
      final snapshot = _convertToSnapshot(nativeSnapshot.ref, null);

      // Store handle
      _activeSnapshots.add(_NativeSnapshotHandle(
        id: snapshot.id,
        pointer: nativeSnapshot,
      ));

      // Add to history if not already present
      if (!_history.any((s) => s.id == snapshot.id)) {
        _history.insert(0, snapshot);
      }

      return snapshot;
    } finally {
      calloc.free(snapshotPtr);
      calloc.free(filePathPtr);
    }
  }

  /// List all saved snapshot files
  Future<List<SnapshotFile>> listSavedSnapshots() async {
    final dir = await snapshotDirectory;
    final directory = Directory(dir);

    if (!await directory.exists()) {
      return [];
    }

    final files = <SnapshotFile>[];
    final headerPtr = calloc<WpSnapshotHeader>();

    try {
      await for (final entity in directory.list()) {
        if (entity is File && entity.path.endsWith('.wps')) {
          final filePathPtr = entity.path.toNativeUtf16();

          try {
            final result = _bindings.getSnapshotInfo(filePathPtr, headerPtr);
            if (result == WpErrorCode.success.value) {
              final header = headerPtr.ref;
              files.add(SnapshotFile(
                filePath: entity.path,
                snapshotId: _readUtf16Array(header.snapshotId, 64),
                targetPath: _readUtf16Array(header.path, wpMaxPath),
                timestamp: _parseTimestamp(
                    _readUtf16Array(header.timestamp, 32)),
                size: header.securityDescriptorSize,
              ));
            }
          } finally {
            calloc.free(filePathPtr);
          }
        }
      }
    } finally {
      calloc.free(headerPtr);
    }

    // Sort by timestamp descending
    files.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return files;
  }

  /// Delete a snapshot
  void deleteSnapshot(String snapshotId) {
    final handleIndex = _activeSnapshots.indexWhere((h) => h.id == snapshotId);
    if (handleIndex != -1) {
      final handle = _activeSnapshots.removeAt(handleIndex);
      _bindings.freeSnapshot(handle.pointer);
    }

    _history.removeWhere((s) => s.id == snapshotId);
  }

  /// Delete saved snapshot file
  Future<void> deleteSnapshotFile(String filePath) async {
    final file = File(filePath);
    if (await file.exists()) {
      await file.delete();
    }
  }

  /// Clear old snapshots from memory
  void clearOldSnapshots(Duration maxAge) {
    final cutoff = DateTime.now().subtract(maxAge);
    final toRemove = _history
        .where((s) => s.createdAt.isBefore(cutoff))
        .map((s) => s.id)
        .toList();

    for (final id in toRemove) {
      deleteSnapshot(id);
    }
  }

  /// Clear all in-memory snapshots
  void clearAll() {
    for (final handle in _activeSnapshots) {
      _bindings.freeSnapshot(handle.pointer);
    }
    _activeSnapshots.clear();
    _history.clear();
  }

  /// Convert native snapshot to Dart model
  PermissionSnapshot _convertToSnapshot(
    WpSnapshot native,
    String? description,
  ) {
    final id = _readUtf16Array(native.snapshotId, 64);
    final path = _readUtf16Array(native.path, wpMaxPath);
    final timestampStr = _readUtf16Array(native.timestamp, 32);
    final nativeDesc = _readUtf16Array(native.description, 256);

    return PermissionSnapshot(
      id: id,
      path: path,
      createdAt: _parseTimestamp(timestampStr),
      description: description ?? (nativeDesc.isNotEmpty ? nativeDesc : null),
    );
  }

  /// Read UTF-16 array to Dart string
  String _readUtf16Array(Array<Uint16> array, int maxLength) {
    final units = <int>[];
    for (var i = 0; i < maxLength; i++) {
      final char = array[i];
      if (char == 0) break;
      units.add(char);
    }
    return String.fromCharCodes(units);
  }

  /// Parse ISO 8601 timestamp
  DateTime _parseTimestamp(String timestamp) {
    try {
      return DateTime.parse(timestamp);
    } catch (_) {
      return DateTime.now();
    }
  }
}

/// Internal class to track native snapshot handles
class _NativeSnapshotHandle {
  final String id;
  final Pointer<WpSnapshot> pointer;

  _NativeSnapshotHandle({required this.id, required this.pointer});
}
