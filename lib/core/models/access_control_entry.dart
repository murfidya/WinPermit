/// Access Control Entry model
///
/// Represents a single permission entry in a DACL.

import '../ffi/winpermit_bindings.dart';

/// Type of ACE (Access Control Entry)
enum AceType {
  accessAllowed(0, 'Allow'),
  accessDenied(1, 'Deny'),
  systemAudit(2, 'Audit');

  final int value;
  final String displayName;

  const AceType(this.value, this.displayName);

  static AceType fromValue(int value) {
    return AceType.values.firstWhere(
      (e) => e.value == value,
      orElse: () => AceType.accessAllowed,
    );
  }
}

/// Access permission level
enum AccessLevel {
  fullControl(accessFullControl, 'Full Control'),
  modify(accessModify, 'Modify'),
  readExecute(accessReadExecute, 'Read & Execute'),
  read(accessRead, 'Read'),
  write(accessWrite, 'Write'),
  custom(0, 'Special Permissions');

  final int accessMask;
  final String displayName;

  const AccessLevel(this.accessMask, this.displayName);

  static AccessLevel fromAccessMask(int mask) {
    // Check for exact matches first
    for (final level in AccessLevel.values) {
      if (level != AccessLevel.custom && level.accessMask == mask) {
        return level;
      }
    }
    // Check for superset matches
    if ((mask & accessFullControl) == accessFullControl) {
      return AccessLevel.fullControl;
    }
    if ((mask & accessModify) == accessModify) {
      return AccessLevel.modify;
    }
    if ((mask & accessReadExecute) == accessReadExecute) {
      return AccessLevel.readExecute;
    }
    if ((mask & accessRead) == accessRead) {
      return AccessLevel.read;
    }
    if ((mask & accessWrite) == accessWrite) {
      return AccessLevel.write;
    }
    return AccessLevel.custom;
  }
}

/// Inheritance flags for an ACE
class AceFlags {
  final bool objectInherit;
  final bool containerInherit;
  final bool noPropagateInherit;
  final bool inheritOnly;
  final bool inherited;

  const AceFlags({
    this.objectInherit = false,
    this.containerInherit = false,
    this.noPropagateInherit = false,
    this.inheritOnly = false,
    this.inherited = false,
  });

  /// Create from native flags byte
  factory AceFlags.fromByte(int flags) {
    return AceFlags(
      objectInherit: (flags & aceFlagObjectInherit) != 0,
      containerInherit: (flags & aceFlagContainerInherit) != 0,
      noPropagateInherit: (flags & aceFlagNoPropagateInherit) != 0,
      inheritOnly: (flags & aceFlagInheritOnly) != 0,
      inherited: (flags & aceFlagInherited) != 0,
    );
  }

  /// Standard inheritance for folders (applies to this folder, subfolders, and files)
  factory AceFlags.folderInheritance() {
    return const AceFlags(
      objectInherit: true,
      containerInherit: true,
    );
  }

  /// No inheritance (this object only)
  factory AceFlags.noInheritance() {
    return const AceFlags();
  }

  /// Convert to native flags byte
  int toByte() {
    int flags = 0;
    if (objectInherit) flags |= aceFlagObjectInherit;
    if (containerInherit) flags |= aceFlagContainerInherit;
    if (noPropagateInherit) flags |= aceFlagNoPropagateInherit;
    if (inheritOnly) flags |= aceFlagInheritOnly;
    if (inherited) flags |= aceFlagInherited;
    return flags;
  }

  /// Get human-readable description
  String get description {
    if (inherited) {
      return 'Inherited';
    }
    if (!objectInherit && !containerInherit) {
      return 'This folder only';
    }
    if (objectInherit && containerInherit && !inheritOnly) {
      return 'This folder, subfolders and files';
    }
    if (containerInherit && !objectInherit && !inheritOnly) {
      return 'This folder and subfolders';
    }
    if (objectInherit && !containerInherit && !inheritOnly) {
      return 'This folder and files';
    }
    if (inheritOnly) {
      if (objectInherit && containerInherit) {
        return 'Subfolders and files only';
      }
      if (containerInherit) {
        return 'Subfolders only';
      }
      if (objectInherit) {
        return 'Files only';
      }
    }
    return 'Custom';
  }

  AceFlags copyWith({
    bool? objectInherit,
    bool? containerInherit,
    bool? noPropagateInherit,
    bool? inheritOnly,
    bool? inherited,
  }) {
    return AceFlags(
      objectInherit: objectInherit ?? this.objectInherit,
      containerInherit: containerInherit ?? this.containerInherit,
      noPropagateInherit: noPropagateInherit ?? this.noPropagateInherit,
      inheritOnly: inheritOnly ?? this.inheritOnly,
      inherited: inherited ?? this.inherited,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AceFlags &&
        other.objectInherit == objectInherit &&
        other.containerInherit == containerInherit &&
        other.noPropagateInherit == noPropagateInherit &&
        other.inheritOnly == inheritOnly &&
        other.inherited == inherited;
  }

  @override
  int get hashCode {
    return Object.hash(
      objectInherit,
      containerInherit,
      noPropagateInherit,
      inheritOnly,
      inherited,
    );
  }
}

/// Represents an Access Control Entry
class AccessControlEntry {
  final String sid;
  final String accountName;
  final String domainName;
  final int accessMask;
  final AceType aceType;
  final AceFlags aceFlags;

  const AccessControlEntry({
    required this.sid,
    required this.accountName,
    required this.domainName,
    required this.accessMask,
    required this.aceType,
    required this.aceFlags,
  });

  /// Get the display name (DOMAIN\Account or just Account)
  String get displayName {
    if (domainName.isNotEmpty) {
      return '$domainName\\$accountName';
    }
    if (accountName.isNotEmpty) {
      return accountName;
    }
    return sid;
  }

  /// Get the access level enum
  AccessLevel get accessLevel => AccessLevel.fromAccessMask(accessMask);

  /// Check if this is an inherited ACE
  bool get isInherited => aceFlags.inherited;

  /// Check if this is an allow ACE
  bool get isAllow => aceType == AceType.accessAllowed;

  /// Check if this is a deny ACE
  bool get isDeny => aceType == AceType.accessDenied;

  /// Create a copy with modified properties
  AccessControlEntry copyWith({
    String? sid,
    String? accountName,
    String? domainName,
    int? accessMask,
    AceType? aceType,
    AceFlags? aceFlags,
  }) {
    return AccessControlEntry(
      sid: sid ?? this.sid,
      accountName: accountName ?? this.accountName,
      domainName: domainName ?? this.domainName,
      accessMask: accessMask ?? this.accessMask,
      aceType: aceType ?? this.aceType,
      aceFlags: aceFlags ?? this.aceFlags,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AccessControlEntry &&
        other.sid == sid &&
        other.accessMask == accessMask &&
        other.aceType == aceType &&
        other.aceFlags == aceFlags;
  }

  @override
  int get hashCode {
    return Object.hash(sid, accessMask, aceType, aceFlags);
  }

  @override
  String toString() {
    return 'AccessControlEntry(${aceType.displayName}: $displayName, ${accessLevel.displayName})';
  }
}
