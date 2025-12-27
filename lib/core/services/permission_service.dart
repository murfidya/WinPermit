/// Permission Service
///
/// High-level service for managing file and folder permissions.

import 'dart:ffi';
import 'package:ffi/ffi.dart';

import '../ffi/native_library.dart';
import '../ffi/winpermit_bindings.dart';
import '../models/access_control_entry.dart';
import '../models/file_permission.dart';

/// Exception thrown when permission operations fail
class PermissionException implements Exception {
  final WpErrorCode errorCode;
  final String path;
  final String? details;

  PermissionException(this.errorCode, this.path, [this.details]);

  String get message => errorCode.message;

  @override
  String toString() {
    final buffer = StringBuffer('PermissionException: $message');
    buffer.writeln('\nPath: $path');
    if (details != null) {
      buffer.writeln('Details: $details');
    }
    return buffer.toString();
  }
}

/// Service for managing file and folder permissions
class PermissionService {
  static PermissionService? _instance;

  PermissionService._();

  /// Get the singleton instance
  static PermissionService get instance {
    _instance ??= PermissionService._();
    return _instance!;
  }

  /// Get the FFI bindings
  WinPermitBindings get _bindings => NativeLibrary.bindings;

  /// Check if running with elevated privileges
  bool get isElevated => NativeLibrary.instance.isElevated;

  /// Get permissions for a file or folder
  Future<FilePermission> getPermissions(String path) async {
    final pathPtr = path.toNativeUtf16();
    final infoPtr = calloc<Pointer<WpPermissionInfo>>();

    try {
      final result = _bindings.getPermissions(pathPtr, infoPtr);
      final errorCode = WpErrorCode.fromValue(result);

      if (errorCode != WpErrorCode.success) {
        throw PermissionException(
          errorCode,
          path,
          NativeLibrary.instance.getLastError(),
        );
      }

      final info = infoPtr.value.ref;
      return _convertToFilePermission(path, info);
    } finally {
      if (infoPtr.value != nullptr) {
        _bindings.freePermissionInfo(infoPtr.value);
      }
      calloc.free(infoPtr);
      calloc.free(pathPtr);
    }
  }

  /// Set permissions on a file or folder
  Future<void> setPermissions(
    String path,
    List<AccessControlEntry> entries, {
    bool replaceExisting = false,
  }) async {
    final pathPtr = path.toNativeUtf16();
    final acesPtr = entries.isNotEmpty
        ? calloc<WpAceEntry>(entries.length)
        : nullptr;

    try {
      // Convert Dart entries to native structs
      for (var i = 0; i < entries.length; i++) {
        _fillAceEntry(acesPtr[i], entries[i]);
      }

      final result = _bindings.setPermissions(
        pathPtr,
        acesPtr,
        entries.length,
        replaceExisting ? 1 : 0,
      );

      final errorCode = WpErrorCode.fromValue(result);
      if (errorCode != WpErrorCode.success) {
        throw PermissionException(
          errorCode,
          path,
          NativeLibrary.instance.getLastError(),
        );
      }
    } finally {
      if (acesPtr != nullptr) {
        calloc.free(acesPtr);
      }
      calloc.free(pathPtr);
    }
  }

  /// Add a single permission entry
  Future<void> addPermission(
    String path, {
    required String sid,
    required int accessMask,
    AceType aceType = AceType.accessAllowed,
    AceFlags? aceFlags,
  }) async {
    final pathPtr = path.toNativeUtf16();
    final sidPtr = sid.toNativeUtf16();
    final flags = aceFlags ?? AceFlags.folderInheritance();

    try {
      final result = _bindings.addAce(
        pathPtr,
        sidPtr,
        accessMask,
        aceType.value,
        flags.toByte(),
      );

      final errorCode = WpErrorCode.fromValue(result);
      if (errorCode != WpErrorCode.success) {
        throw PermissionException(
          errorCode,
          path,
          NativeLibrary.instance.getLastError(),
        );
      }
    } finally {
      calloc.free(pathPtr);
      calloc.free(sidPtr);
    }
  }

  /// Remove permission entry for a specific SID
  Future<void> removePermission(String path, String sid) async {
    final pathPtr = path.toNativeUtf16();
    final sidPtr = sid.toNativeUtf16();

    try {
      final result = _bindings.removeAce(pathPtr, sidPtr);

      final errorCode = WpErrorCode.fromValue(result);
      if (errorCode != WpErrorCode.success) {
        throw PermissionException(
          errorCode,
          path,
          NativeLibrary.instance.getLastError(),
        );
      }
    } finally {
      calloc.free(pathPtr);
      calloc.free(sidPtr);
    }
  }

  /// Enable inheritance from parent
  Future<void> enableInheritance(String path) async {
    final pathPtr = path.toNativeUtf16();

    try {
      final result = _bindings.enableInheritance(pathPtr);

      final errorCode = WpErrorCode.fromValue(result);
      if (errorCode != WpErrorCode.success) {
        throw PermissionException(
          errorCode,
          path,
          NativeLibrary.instance.getLastError(),
        );
      }
    } finally {
      calloc.free(pathPtr);
    }
  }

  /// Disable inheritance (optionally keep inherited ACEs as explicit)
  Future<void> disableInheritance(
    String path, {
    bool keepInheritedAces = true,
  }) async {
    final pathPtr = path.toNativeUtf16();

    try {
      final result = _bindings.disableInheritance(
        pathPtr,
        keepInheritedAces ? 1 : 0,
      );

      final errorCode = WpErrorCode.fromValue(result);
      if (errorCode != WpErrorCode.success) {
        throw PermissionException(
          errorCode,
          path,
          NativeLibrary.instance.getLastError(),
        );
      }
    } finally {
      calloc.free(pathPtr);
    }
  }

  /// Reset permissions to inherit from parent
  Future<void> resetToInherited(String path) async {
    final pathPtr = path.toNativeUtf16();

    try {
      final result = _bindings.resetToInherited(pathPtr);

      final errorCode = WpErrorCode.fromValue(result);
      if (errorCode != WpErrorCode.success) {
        throw PermissionException(
          errorCode,
          path,
          NativeLibrary.instance.getLastError(),
        );
      }
    } finally {
      calloc.free(pathPtr);
    }
  }

  /// Set the owner of a file or folder
  Future<void> setOwner(String path, String sidString) async {
    final pathPtr = path.toNativeUtf16();
    final sidPtr = sidString.toNativeUtf16();

    try {
      final result = _bindings.setOwner(pathPtr, sidPtr);

      final errorCode = WpErrorCode.fromValue(result);
      if (errorCode != WpErrorCode.success) {
        throw PermissionException(
          errorCode,
          path,
          NativeLibrary.instance.getLastError(),
        );
      }
    } finally {
      calloc.free(pathPtr);
      calloc.free(sidPtr);
    }
  }

  /// Take ownership (set current user as owner)
  Future<void> takeOwnership(String path) async {
    final pathPtr = path.toNativeUtf16();

    try {
      final result = _bindings.takeOwnership(pathPtr);

      final errorCode = WpErrorCode.fromValue(result);
      if (errorCode != WpErrorCode.success) {
        throw PermissionException(
          errorCode,
          path,
          NativeLibrary.instance.getLastError(),
        );
      }
    } finally {
      calloc.free(pathPtr);
    }
  }

  /// Get effective permissions for a specific user/group
  Future<int> getEffectivePermissions(String path, String sidString) async {
    final pathPtr = path.toNativeUtf16();
    final sidPtr = sidString.toNativeUtf16();
    final accessMaskPtr = calloc<Uint32>();

    try {
      final result = _bindings.getEffectivePermissions(
        pathPtr,
        sidPtr,
        accessMaskPtr,
      );

      final errorCode = WpErrorCode.fromValue(result);
      if (errorCode != WpErrorCode.success) {
        throw PermissionException(
          errorCode,
          path,
          NativeLibrary.instance.getLastError(),
        );
      }

      return accessMaskPtr.value;
    } finally {
      calloc.free(pathPtr);
      calloc.free(sidPtr);
      calloc.free(accessMaskPtr);
    }
  }

  /// Convert native permission info to Dart model
  FilePermission _convertToFilePermission(String path, WpPermissionInfo info) {
    final entries = <AccessControlEntry>[];

    for (var i = 0; i < info.aceCount; i++) {
      final ace = info.aces[i];
      entries.add(AccessControlEntry(
        sid: _readUtf16Array(ace.sidString, wpMaxSidString),
        accountName: _readUtf16Array(ace.accountName, wpMaxAccountName),
        domainName: _readUtf16Array(ace.domainName, wpMaxDomainName),
        accessMask: ace.accessMask,
        aceType: AceType.fromValue(ace.aceType),
        aceFlags: AceFlags.fromByte(ace.aceFlags),
      ));
    }

    return FilePermission(
      path: path,
      owner: SecurityPrincipal(
        sid: _readUtf16Array(info.ownerSid, wpMaxSidString),
        accountName: _readUtf16Array(info.ownerName, wpMaxAccountName),
        domainName: _readUtf16Array(info.ownerDomain, wpMaxDomainName),
      ),
      group: SecurityPrincipal(
        sid: _readUtf16Array(info.groupSid, wpMaxSidString),
        accountName: _readUtf16Array(info.groupName, wpMaxAccountName),
        domainName: _readUtf16Array(info.groupDomain, wpMaxDomainName),
      ),
      entries: entries,
    );
  }

  /// Fill native ACE entry from Dart model
  void _fillAceEntry(WpAceEntry entry, AccessControlEntry ace) {
    _writeUtf16Array(entry.sidString, ace.sid, wpMaxSidString);
    _writeUtf16Array(entry.accountName, ace.accountName, wpMaxAccountName);
    _writeUtf16Array(entry.domainName, ace.domainName, wpMaxDomainName);
    entry.accessMask = ace.accessMask;
    entry.aceType = ace.aceType.value;
    entry.aceFlags = ace.aceFlags.toByte();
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

  /// Write Dart string to UTF-16 array
  void _writeUtf16Array(Array<Uint16> array, String str, int maxLength) {
    final units = str.codeUnits;
    for (var i = 0; i < maxLength; i++) {
      array[i] = i < units.length ? units[i] : 0;
    }
  }
}
