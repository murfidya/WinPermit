/// File/Folder Permission model
///
/// Represents the complete permission information for a file or folder.

import 'access_control_entry.dart';

/// Represents the security principal (owner or group)
class SecurityPrincipal {
  final String sid;
  final String accountName;
  final String domainName;

  const SecurityPrincipal({
    required this.sid,
    required this.accountName,
    required this.domainName,
  });

  /// Get the display name (DOMAIN\Account or just Account)
  String get displayName {
    if (domainName.isNotEmpty && accountName.isNotEmpty) {
      return '$domainName\\$accountName';
    }
    if (accountName.isNotEmpty) {
      return accountName;
    }
    return sid;
  }

  bool get isEmpty => sid.isEmpty;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SecurityPrincipal && other.sid == sid;
  }

  @override
  int get hashCode => sid.hashCode;

  @override
  String toString() => 'SecurityPrincipal($displayName)';
}

/// Represents complete permission information for a file or folder
class FilePermission {
  final String path;
  final SecurityPrincipal owner;
  final SecurityPrincipal group;
  final List<AccessControlEntry> entries;

  const FilePermission({
    required this.path,
    required this.owner,
    required this.group,
    required this.entries,
  });

  /// Create an empty permission object
  factory FilePermission.empty(String path) {
    return FilePermission(
      path: path,
      owner: const SecurityPrincipal(sid: '', accountName: '', domainName: ''),
      group: const SecurityPrincipal(sid: '', accountName: '', domainName: ''),
      entries: const [],
    );
  }

  /// Get only allow entries
  List<AccessControlEntry> get allowEntries =>
      entries.where((e) => e.isAllow).toList();

  /// Get only deny entries
  List<AccessControlEntry> get denyEntries =>
      entries.where((e) => e.isDeny).toList();

  /// Get only inherited entries
  List<AccessControlEntry> get inheritedEntries =>
      entries.where((e) => e.isInherited).toList();

  /// Get only explicit (non-inherited) entries
  List<AccessControlEntry> get explicitEntries =>
      entries.where((e) => !e.isInherited).toList();

  /// Check if any permissions are inherited
  bool get hasInheritedPermissions =>
      entries.any((e) => e.isInherited);

  /// Check if any permissions are explicit
  bool get hasExplicitPermissions =>
      entries.any((e) => !e.isInherited);

  /// Get unique principals (users/groups) with permissions
  List<String> get principals =>
      entries.map((e) => e.sid).toSet().toList();

  /// Get entries for a specific principal
  List<AccessControlEntry> entriesFor(String sid) =>
      entries.where((e) => e.sid == sid).toList();

  /// Create a copy with modified entries
  FilePermission copyWith({
    String? path,
    SecurityPrincipal? owner,
    SecurityPrincipal? group,
    List<AccessControlEntry>? entries,
  }) {
    return FilePermission(
      path: path ?? this.path,
      owner: owner ?? this.owner,
      group: group ?? this.group,
      entries: entries ?? this.entries,
    );
  }

  @override
  String toString() {
    return 'FilePermission(path: $path, owner: ${owner.displayName}, entries: ${entries.length})';
  }
}

/// Represents a file or folder item in the browser
class FileSystemItem {
  final String path;
  final String name;
  final bool isDirectory;
  final DateTime? modified;
  final int? size;

  const FileSystemItem({
    required this.path,
    required this.name,
    required this.isDirectory,
    this.modified,
    this.size,
  });

  /// Get the file extension (empty for directories)
  String get extension {
    if (isDirectory) return '';
    final dotIndex = name.lastIndexOf('.');
    if (dotIndex == -1 || dotIndex == name.length - 1) return '';
    return name.substring(dotIndex + 1).toLowerCase();
  }

  /// Get the parent directory path
  String get parentPath {
    final lastSep = path.lastIndexOf('\\');
    if (lastSep == -1) return '';
    return path.substring(0, lastSep);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is FileSystemItem && other.path == path;
  }

  @override
  int get hashCode => path.hashCode;

  @override
  String toString() => 'FileSystemItem($name, isDir: $isDirectory)';
}
