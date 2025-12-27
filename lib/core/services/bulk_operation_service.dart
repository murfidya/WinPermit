/// Bulk Operation Service
///
/// Handles bulk permission operations on multiple files/folders.

import 'dart:async';
import 'dart:io';

import '../ffi/native_library.dart';
import '../ffi/winpermit_bindings.dart';
import '../models/access_control_entry.dart';
import 'permission_service.dart';
import 'snapshot_service.dart';

/// Result of a bulk operation on a single item
class BulkOperationResult {
  final String path;
  final bool success;
  final String? error;

  const BulkOperationResult({
    required this.path,
    required this.success,
    this.error,
  });
}

/// Progress information for bulk operations
class BulkOperationProgress {
  final int processed;
  final int total;
  final int succeeded;
  final int failed;
  final String currentPath;

  const BulkOperationProgress({
    required this.processed,
    required this.total,
    required this.succeeded,
    required this.failed,
    required this.currentPath,
  });

  double get percentage => total > 0 ? processed / total : 0;
  bool get isComplete => processed >= total;
}

/// Service for bulk permission operations
class BulkOperationService {
  static BulkOperationService? _instance;

  BulkOperationService._();

  /// Get the singleton instance
  static BulkOperationService get instance {
    _instance ??= BulkOperationService._();
    return _instance!;
  }

  /// Apply permissions to multiple paths
  Stream<BulkOperationProgress> applyToMultiple({
    required List<String> paths,
    required List<AccessControlEntry> entries,
    bool replaceExisting = false,
    bool createSnapshots = true,
  }) async* {
    final total = paths.length;
    var processed = 0;
    var succeeded = 0;
    var failed = 0;

    for (final path in paths) {
      yield BulkOperationProgress(
        processed: processed,
        total: total,
        succeeded: succeeded,
        failed: failed,
        currentPath: path,
      );

      try {
        // Create snapshot if enabled
        if (createSnapshots) {
          try {
            await SnapshotService.instance.createSnapshot(
              path,
              description: 'Bulk operation',
            );
          } catch (_) {
            // Snapshot failed, continue anyway
          }
        }

        // Apply permissions
        await PermissionService.instance.setPermissions(
          path,
          entries,
          replaceExisting: replaceExisting,
        );

        succeeded++;
      } catch (e) {
        failed++;
      }

      processed++;
    }

    yield BulkOperationProgress(
      processed: processed,
      total: total,
      succeeded: succeeded,
      failed: failed,
      currentPath: '',
    );
  }

  /// Apply permissions recursively to a folder and its contents
  Stream<BulkOperationProgress> applyRecursive({
    required String rootPath,
    required List<AccessControlEntry> entries,
    bool replaceExisting = false,
    bool createRootSnapshot = true,
  }) async* {
    // Create snapshot of root before starting
    if (createRootSnapshot) {
      try {
        await SnapshotService.instance.createSnapshot(
          rootPath,
          description: 'Before recursive permission change',
        );
      } catch (_) {
        // Snapshot failed, continue anyway
      }
    }

    // First, collect all paths
    final paths = await _collectPaths(rootPath);
    final total = paths.length;
    var processed = 0;
    var succeeded = 0;
    var failed = 0;

    for (final path in paths) {
      yield BulkOperationProgress(
        processed: processed,
        total: total,
        succeeded: succeeded,
        failed: failed,
        currentPath: path,
      );

      try {
        await PermissionService.instance.setPermissions(
          path,
          entries,
          replaceExisting: replaceExisting,
        );
        succeeded++;
      } catch (e) {
        failed++;
      }

      processed++;
    }

    yield BulkOperationProgress(
      processed: processed,
      total: total,
      succeeded: succeeded,
      failed: failed,
      currentPath: '',
    );
  }

  /// Collect all paths recursively
  Future<List<String>> _collectPaths(String rootPath) async {
    final paths = <String>[rootPath];

    try {
      final dir = await Directory(rootPath).exists()
          ? Directory(rootPath)
          : null;

      if (dir != null) {
        await for (final entity in dir.list(recursive: true)) {
          paths.add(entity.path);
        }
      }
    } catch (_) {
      // Access denied or other error
    }

    return paths;
  }

  /// Take ownership of multiple paths
  Stream<BulkOperationProgress> takeOwnershipMultiple({
    required List<String> paths,
  }) async* {
    final total = paths.length;
    var processed = 0;
    var succeeded = 0;
    var failed = 0;

    for (final path in paths) {
      yield BulkOperationProgress(
        processed: processed,
        total: total,
        succeeded: succeeded,
        failed: failed,
        currentPath: path,
      );

      try {
        await PermissionService.instance.takeOwnership(path);
        succeeded++;
      } catch (e) {
        failed++;
      }

      processed++;
    }

    yield BulkOperationProgress(
      processed: processed,
      total: total,
      succeeded: succeeded,
      failed: failed,
      currentPath: '',
    );
  }

  /// Reset permissions to inherited for multiple paths
  Stream<BulkOperationProgress> resetToInheritedMultiple({
    required List<String> paths,
    bool createSnapshots = true,
  }) async* {
    final total = paths.length;
    var processed = 0;
    var succeeded = 0;
    var failed = 0;

    for (final path in paths) {
      yield BulkOperationProgress(
        processed: processed,
        total: total,
        succeeded: succeeded,
        failed: failed,
        currentPath: path,
      );

      try {
        if (createSnapshots) {
          try {
            await SnapshotService.instance.createSnapshot(
              path,
              description: 'Before reset to inherited',
            );
          } catch (_) {}
        }

        await PermissionService.instance.resetToInherited(path);
        succeeded++;
      } catch (e) {
        failed++;
      }

      processed++;
    }

    yield BulkOperationProgress(
      processed: processed,
      total: total,
      succeeded: succeeded,
      failed: failed,
      currentPath: '',
    );
  }
}
