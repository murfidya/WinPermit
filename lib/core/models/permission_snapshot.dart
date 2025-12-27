/// Permission Snapshot model
///
/// Represents a saved state of permissions that can be restored later.

/// Represents a permission snapshot for undo functionality
class PermissionSnapshot {
  final String id;
  final String path;
  final DateTime createdAt;
  final String? description;
  final bool isRestored;
  final DateTime? restoredAt;

  const PermissionSnapshot({
    required this.id,
    required this.path,
    required this.createdAt,
    this.description,
    this.isRestored = false,
    this.restoredAt,
  });

  /// Create a copy with modified properties
  PermissionSnapshot copyWith({
    String? id,
    String? path,
    DateTime? createdAt,
    String? description,
    bool? isRestored,
    DateTime? restoredAt,
  }) {
    return PermissionSnapshot(
      id: id ?? this.id,
      path: path ?? this.path,
      createdAt: createdAt ?? this.createdAt,
      description: description ?? this.description,
      isRestored: isRestored ?? this.isRestored,
      restoredAt: restoredAt ?? this.restoredAt,
    );
  }

  /// Get a short display name for the snapshot
  String get displayName {
    if (description != null && description!.isNotEmpty) {
      return description!;
    }
    return 'Snapshot ${id.substring(0, 8)}';
  }

  /// Get formatted creation time
  String get formattedCreatedAt {
    return '${createdAt.year}-${createdAt.month.toString().padLeft(2, '0')}-'
        '${createdAt.day.toString().padLeft(2, '0')} '
        '${createdAt.hour.toString().padLeft(2, '0')}:'
        '${createdAt.minute.toString().padLeft(2, '0')}:'
        '${createdAt.second.toString().padLeft(2, '0')}';
  }

  /// Get relative time description
  String get relativeTime {
    final now = DateTime.now();
    final diff = now.difference(createdAt);

    if (diff.inSeconds < 60) {
      return 'Just now';
    } else if (diff.inMinutes < 60) {
      return '${diff.inMinutes} minute${diff.inMinutes == 1 ? '' : 's'} ago';
    } else if (diff.inHours < 24) {
      return '${diff.inHours} hour${diff.inHours == 1 ? '' : 's'} ago';
    } else if (diff.inDays < 7) {
      return '${diff.inDays} day${diff.inDays == 1 ? '' : 's'} ago';
    } else {
      return formattedCreatedAt;
    }
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PermissionSnapshot && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() {
    return 'PermissionSnapshot(id: $id, path: $path, created: $formattedCreatedAt)';
  }
}

/// Represents a saved snapshot file
class SnapshotFile {
  final String filePath;
  final String snapshotId;
  final String targetPath;
  final DateTime timestamp;
  final int size;

  const SnapshotFile({
    required this.filePath,
    required this.snapshotId,
    required this.targetPath,
    required this.timestamp,
    required this.size,
  });

  /// Get the file name
  String get fileName {
    final lastSep = filePath.lastIndexOf('\\');
    if (lastSep == -1) return filePath;
    return filePath.substring(lastSep + 1);
  }

  @override
  String toString() {
    return 'SnapshotFile($fileName, target: $targetPath)';
  }
}
