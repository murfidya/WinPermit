/// WinPermit Core - Dart FFI Bindings
///
/// This file contains the FFI bindings for the WinPermit native library.
/// It provides low-level access to Windows security APIs for managing
/// file and folder permissions.

// ignore_for_file: non_constant_identifier_names, camel_case_types

import 'dart:ffi';
import 'package:ffi/ffi.dart';

// ============================================================================
// Error Codes
// ============================================================================

/// Error codes returned by WinPermit functions
enum WpErrorCode {
  success(0),
  invalidParam(1),
  accessDenied(2),
  invalidSid(3),
  memoryAllocation(4),
  daclOperation(5),
  snapshotFailed(6),
  restoreFailed(7),
  pathNotFound(8),
  fileOperation(9),
  notElevated(10),
  invalidSnapshot(11);

  final int value;
  const WpErrorCode(this.value);

  static WpErrorCode fromValue(int value) {
    return WpErrorCode.values.firstWhere(
      (e) => e.value == value,
      orElse: () => WpErrorCode.daclOperation,
    );
  }

  String get message {
    switch (this) {
      case WpErrorCode.success:
        return 'Success';
      case WpErrorCode.invalidParam:
        return 'Invalid parameter';
      case WpErrorCode.accessDenied:
        return 'Access denied. Try running as Administrator.';
      case WpErrorCode.invalidSid:
        return 'Invalid SID';
      case WpErrorCode.memoryAllocation:
        return 'Memory allocation failed';
      case WpErrorCode.daclOperation:
        return 'DACL operation failed';
      case WpErrorCode.snapshotFailed:
        return 'Snapshot creation failed';
      case WpErrorCode.restoreFailed:
        return 'Snapshot restore failed';
      case WpErrorCode.pathNotFound:
        return 'Path not found';
      case WpErrorCode.fileOperation:
        return 'File operation failed';
      case WpErrorCode.notElevated:
        return 'Elevation required';
      case WpErrorCode.invalidSnapshot:
        return 'Invalid snapshot file';
    }
  }
}

// ============================================================================
// Constants
// ============================================================================

/// Maximum path length
const int wpMaxPath = 32768;

/// Maximum SID string length
const int wpMaxSidString = 256;

/// Maximum account name length
const int wpMaxAccountName = 256;

/// Maximum domain name length
const int wpMaxDomainName = 256;

// ACE Types
const int aceTypeAccessAllowed = 0;
const int aceTypeAccessDenied = 1;
const int aceTypeSystemAudit = 2;

// ACE Flags
const int aceFlagObjectInherit = 0x01;
const int aceFlagContainerInherit = 0x02;
const int aceFlagNoPropagateInherit = 0x04;
const int aceFlagInheritOnly = 0x08;
const int aceFlagInherited = 0x10;

// Common Access Masks
const int accessFullControl = 0x001F01FF;
const int accessModify = 0x001301BF;
const int accessReadExecute = 0x001200A9;
const int accessRead = 0x00120089;
const int accessWrite = 0x00100116;

// Well-Known SID Types
const int sidTypeNull = 0;
const int sidTypeWorld = 1; // Everyone
const int sidTypeLocal = 2;
const int sidTypeCreatorOwner = 3;
const int sidTypeCreatorGroup = 4;
const int sidTypeNtAuthority = 5;
const int sidTypeDialup = 6;
const int sidTypeNetwork = 7;
const int sidTypeBatch = 8;
const int sidTypeInteractive = 9;
const int sidTypeService = 10;
const int sidTypeAnonymous = 11;
const int sidTypeAuthenticatedUser = 17;
const int sidTypeLocalSystem = 22;
const int sidTypeBuiltinAdministrators = 26;
const int sidTypeBuiltinUsers = 27;

// ============================================================================
// Structures
// ============================================================================

/// Access Control Entry representation
final class WpAceEntry extends Struct {
  @Array(wpMaxSidString)
  external Array<Uint16> sidString;

  @Array(wpMaxAccountName)
  external Array<Uint16> accountName;

  @Array(wpMaxDomainName)
  external Array<Uint16> domainName;

  @Uint32()
  external int accessMask;

  @Uint8()
  external int aceType;

  @Uint8()
  external int aceFlags;

  @Array(2)
  external Array<Uint8> padding;
}

/// Permission information for a single path
final class WpPermissionInfo extends Struct {
  @Array(wpMaxPath)
  external Array<Uint16> path;

  @Array(wpMaxSidString)
  external Array<Uint16> ownerSid;

  @Array(wpMaxAccountName)
  external Array<Uint16> ownerName;

  @Array(wpMaxDomainName)
  external Array<Uint16> ownerDomain;

  @Array(wpMaxSidString)
  external Array<Uint16> groupSid;

  @Array(wpMaxAccountName)
  external Array<Uint16> groupName;

  @Array(wpMaxDomainName)
  external Array<Uint16> groupDomain;

  @Uint32()
  external int aceCount;

  @Uint32()
  external int padding;

  external Pointer<WpAceEntry> aces;
}

/// Snapshot data structure
final class WpSnapshot extends Struct {
  @Array(64)
  external Array<Uint16> snapshotId;

  @Array(wpMaxPath)
  external Array<Uint16> path;

  @Array(32)
  external Array<Uint16> timestamp;

  @Array(256)
  external Array<Uint16> description;

  @Uint32()
  external int securityDescriptorSize;

  @Uint32()
  external int flags;

  external Pointer<Uint8> securityDescriptor;
}

/// Snapshot header for file storage
final class WpSnapshotHeader extends Struct {
  @Uint32()
  external int magic;

  @Uint32()
  external int version;

  @Array(64)
  external Array<Uint16> snapshotId;

  @Array(wpMaxPath)
  external Array<Uint16> path;

  @Array(32)
  external Array<Uint16> timestamp;

  @Uint32()
  external int securityDescriptorSize;

  @Uint32()
  external int flags;

  @Array(32)
  external Array<Uint8> checksum;
}

/// Bulk operation result item
final class WpBulkResultItem extends Struct {
  @Array(wpMaxPath)
  external Array<Uint16> path;

  @Int32()
  external int result;

  @Array(1024)
  external Array<Uint16> errorMessage;
}

/// Progress information for recursive operations
final class WpProgressInfo extends Struct {
  @Array(wpMaxPath)
  external Array<Uint16> currentPath;

  @Uint32()
  external int processedCount;

  @Uint32()
  external int totalCount;

  @Uint32()
  external int successCount;

  @Uint32()
  external int errorCount;
}

// ============================================================================
// Function Typedefs - Native
// ============================================================================

typedef WpInitializeNative = Int32 Function();
typedef WpCleanupNative = Void Function();
typedef WpIsElevatedNative = Int32 Function();
typedef WpGetLastErrorMessageNative = Pointer<Utf16> Function();
typedef WpGetErrorMessageNative = Pointer<Utf16> Function(Int32 code);

typedef WpGetPermissionsNative = Int32 Function(
  Pointer<Utf16> path,
  Pointer<Pointer<WpPermissionInfo>> outInfo,
);

typedef WpFreePermissionInfoNative = Void Function(
  Pointer<WpPermissionInfo> info,
);

typedef WpGetEffectivePermissionsNative = Int32 Function(
  Pointer<Utf16> path,
  Pointer<Utf16> sidString,
  Pointer<Uint32> outAccessMask,
);

typedef WpSetPermissionsNative = Int32 Function(
  Pointer<Utf16> path,
  Pointer<WpAceEntry> aces,
  Uint32 aceCount,
  Int32 replaceExisting,
);

typedef WpAddAceNative = Int32 Function(
  Pointer<Utf16> path,
  Pointer<Utf16> sidString,
  Uint32 accessMask,
  Uint8 aceType,
  Uint8 aceFlags,
);

typedef WpRemoveAceNative = Int32 Function(
  Pointer<Utf16> path,
  Pointer<Utf16> sidString,
);

typedef WpEnableInheritanceNative = Int32 Function(Pointer<Utf16> path);
typedef WpDisableInheritanceNative = Int32 Function(
  Pointer<Utf16> path,
  Int32 keepInheritedAces,
);
typedef WpResetToInheritedNative = Int32 Function(Pointer<Utf16> path);

typedef WpSetOwnerNative = Int32 Function(
  Pointer<Utf16> path,
  Pointer<Utf16> sidString,
);
typedef WpSetGroupNative = Int32 Function(
  Pointer<Utf16> path,
  Pointer<Utf16> sidString,
);
typedef WpTakeOwnershipNative = Int32 Function(Pointer<Utf16> path);

typedef WpLookupSidNative = Int32 Function(
  Pointer<Utf16> sidString,
  Pointer<Utf16> outAccountName,
  Uint32 accountNameSize,
  Pointer<Utf16> outDomainName,
  Uint32 domainNameSize,
);

typedef WpLookupAccountNameNative = Int32 Function(
  Pointer<Utf16> systemName,
  Pointer<Utf16> accountName,
  Pointer<Utf16> outSidString,
  Uint32 sidStringSize,
);

typedef WpGetWellKnownSidNative = Int32 Function(
  Int32 sidType,
  Pointer<Utf16> outSidString,
  Uint32 sidStringSize,
);

typedef WpIsValidSidNative = Int32 Function(Pointer<Utf16> sidString);

typedef WpCreateSnapshotNative = Int32 Function(
  Pointer<Utf16> path,
  Pointer<Utf16> description,
  Pointer<Pointer<WpSnapshot>> outSnapshot,
);

typedef WpRestoreSnapshotNative = Int32 Function(Pointer<WpSnapshot> snapshot);

typedef WpSaveSnapshotToFileNative = Int32 Function(
  Pointer<WpSnapshot> snapshot,
  Pointer<Utf16> filePath,
);

typedef WpLoadSnapshotFromFileNative = Int32 Function(
  Pointer<Utf16> filePath,
  Pointer<Pointer<WpSnapshot>> outSnapshot,
);

typedef WpFreeSnapshotNative = Void Function(Pointer<WpSnapshot> snapshot);

typedef WpGetSnapshotInfoNative = Int32 Function(
  Pointer<Utf16> filePath,
  Pointer<WpSnapshotHeader> outHeader,
);

typedef WpBulkSetPermissionsNative = Int32 Function(
  Pointer<Pointer<Utf16>> paths,
  Uint32 pathCount,
  Pointer<WpAceEntry> aces,
  Uint32 aceCount,
  Int32 replaceExisting,
  Pointer<Pointer<WpBulkResultItem>> outResults,
);

typedef WpFreeBulkResultsNative = Void Function(
  Pointer<WpBulkResultItem> results,
  Uint32 count,
);

// ============================================================================
// Function Typedefs - Dart
// ============================================================================

typedef WpInitializeDart = int Function();
typedef WpCleanupDart = void Function();
typedef WpIsElevatedDart = int Function();
typedef WpGetLastErrorMessageDart = Pointer<Utf16> Function();
typedef WpGetErrorMessageDart = Pointer<Utf16> Function(int code);

typedef WpGetPermissionsDart = int Function(
  Pointer<Utf16> path,
  Pointer<Pointer<WpPermissionInfo>> outInfo,
);

typedef WpFreePermissionInfoDart = void Function(
  Pointer<WpPermissionInfo> info,
);

typedef WpGetEffectivePermissionsDart = int Function(
  Pointer<Utf16> path,
  Pointer<Utf16> sidString,
  Pointer<Uint32> outAccessMask,
);

typedef WpSetPermissionsDart = int Function(
  Pointer<Utf16> path,
  Pointer<WpAceEntry> aces,
  int aceCount,
  int replaceExisting,
);

typedef WpAddAceDart = int Function(
  Pointer<Utf16> path,
  Pointer<Utf16> sidString,
  int accessMask,
  int aceType,
  int aceFlags,
);

typedef WpRemoveAceDart = int Function(
  Pointer<Utf16> path,
  Pointer<Utf16> sidString,
);

typedef WpEnableInheritanceDart = int Function(Pointer<Utf16> path);
typedef WpDisableInheritanceDart = int Function(
  Pointer<Utf16> path,
  int keepInheritedAces,
);
typedef WpResetToInheritedDart = int Function(Pointer<Utf16> path);

typedef WpSetOwnerDart = int Function(
  Pointer<Utf16> path,
  Pointer<Utf16> sidString,
);
typedef WpSetGroupDart = int Function(
  Pointer<Utf16> path,
  Pointer<Utf16> sidString,
);
typedef WpTakeOwnershipDart = int Function(Pointer<Utf16> path);

typedef WpLookupSidDart = int Function(
  Pointer<Utf16> sidString,
  Pointer<Utf16> outAccountName,
  int accountNameSize,
  Pointer<Utf16> outDomainName,
  int domainNameSize,
);

typedef WpLookupAccountNameDart = int Function(
  Pointer<Utf16> systemName,
  Pointer<Utf16> accountName,
  Pointer<Utf16> outSidString,
  int sidStringSize,
);

typedef WpGetWellKnownSidDart = int Function(
  int sidType,
  Pointer<Utf16> outSidString,
  int sidStringSize,
);

typedef WpIsValidSidDart = int Function(Pointer<Utf16> sidString);

typedef WpCreateSnapshotDart = int Function(
  Pointer<Utf16> path,
  Pointer<Utf16> description,
  Pointer<Pointer<WpSnapshot>> outSnapshot,
);

typedef WpRestoreSnapshotDart = int Function(Pointer<WpSnapshot> snapshot);

typedef WpSaveSnapshotToFileDart = int Function(
  Pointer<WpSnapshot> snapshot,
  Pointer<Utf16> filePath,
);

typedef WpLoadSnapshotFromFileDart = int Function(
  Pointer<Utf16> filePath,
  Pointer<Pointer<WpSnapshot>> outSnapshot,
);

typedef WpFreeSnapshotDart = void Function(Pointer<WpSnapshot> snapshot);

typedef WpGetSnapshotInfoDart = int Function(
  Pointer<Utf16> filePath,
  Pointer<WpSnapshotHeader> outHeader,
);

typedef WpBulkSetPermissionsDart = int Function(
  Pointer<Pointer<Utf16>> paths,
  int pathCount,
  Pointer<WpAceEntry> aces,
  int aceCount,
  int replaceExisting,
  Pointer<Pointer<WpBulkResultItem>> outResults,
);

typedef WpFreeBulkResultsDart = void Function(
  Pointer<WpBulkResultItem> results,
  int count,
);

// ============================================================================
// Bindings Class
// ============================================================================

/// Low-level FFI bindings to the WinPermit native library
class WinPermitBindings {
  final DynamicLibrary _lib;

  // Initialization
  late final WpInitializeDart initialize;
  late final WpCleanupDart cleanup;
  late final WpIsElevatedDart isElevated;
  late final WpGetLastErrorMessageDart getLastErrorMessage;
  late final WpGetErrorMessageDart getErrorMessage;

  // Permission queries
  late final WpGetPermissionsDart getPermissions;
  late final WpFreePermissionInfoDart freePermissionInfo;
  late final WpGetEffectivePermissionsDart getEffectivePermissions;

  // Permission modifications
  late final WpSetPermissionsDart setPermissions;
  late final WpAddAceDart addAce;
  late final WpRemoveAceDart removeAce;

  // Inheritance
  late final WpEnableInheritanceDart enableInheritance;
  late final WpDisableInheritanceDart disableInheritance;
  late final WpResetToInheritedDart resetToInherited;

  // Owner/Group
  late final WpSetOwnerDart setOwner;
  late final WpSetGroupDart setGroup;
  late final WpTakeOwnershipDart takeOwnership;

  // SID operations
  late final WpLookupSidDart lookupSid;
  late final WpLookupAccountNameDart lookupAccountName;
  late final WpGetWellKnownSidDart getWellKnownSid;
  late final WpIsValidSidDart isValidSid;

  // Snapshot operations
  late final WpCreateSnapshotDart createSnapshot;
  late final WpRestoreSnapshotDart restoreSnapshot;
  late final WpSaveSnapshotToFileDart saveSnapshotToFile;
  late final WpLoadSnapshotFromFileDart loadSnapshotFromFile;
  late final WpFreeSnapshotDart freeSnapshot;
  late final WpGetSnapshotInfoDart getSnapshotInfo;

  // Bulk operations
  late final WpBulkSetPermissionsDart bulkSetPermissions;
  late final WpFreeBulkResultsDart freeBulkResults;

  WinPermitBindings(this._lib) {
    _bindFunctions();
  }

  void _bindFunctions() {
    // Initialization
    initialize = _lib.lookupFunction<WpInitializeNative, WpInitializeDart>(
      'WpInitialize',
    );
    cleanup = _lib.lookupFunction<WpCleanupNative, WpCleanupDart>(
      'WpCleanup',
    );
    isElevated = _lib.lookupFunction<WpIsElevatedNative, WpIsElevatedDart>(
      'WpIsElevated',
    );
    getLastErrorMessage = _lib.lookupFunction<
        WpGetLastErrorMessageNative,
        WpGetLastErrorMessageDart>('WpGetLastErrorMessage');
    getErrorMessage = _lib
        .lookupFunction<WpGetErrorMessageNative, WpGetErrorMessageDart>(
            'WpGetErrorMessage');

    // Permission queries
    getPermissions = _lib
        .lookupFunction<WpGetPermissionsNative, WpGetPermissionsDart>(
            'WpGetPermissions');
    freePermissionInfo = _lib.lookupFunction<WpFreePermissionInfoNative,
        WpFreePermissionInfoDart>('WpFreePermissionInfo');
    getEffectivePermissions = _lib.lookupFunction<
        WpGetEffectivePermissionsNative,
        WpGetEffectivePermissionsDart>('WpGetEffectivePermissions');

    // Permission modifications
    setPermissions = _lib
        .lookupFunction<WpSetPermissionsNative, WpSetPermissionsDart>(
            'WpSetPermissions');
    addAce =
        _lib.lookupFunction<WpAddAceNative, WpAddAceDart>('WpAddAce');
    removeAce =
        _lib.lookupFunction<WpRemoveAceNative, WpRemoveAceDart>('WpRemoveAce');

    // Inheritance
    enableInheritance = _lib
        .lookupFunction<WpEnableInheritanceNative, WpEnableInheritanceDart>(
            'WpEnableInheritance');
    disableInheritance = _lib
        .lookupFunction<WpDisableInheritanceNative, WpDisableInheritanceDart>(
            'WpDisableInheritance');
    resetToInherited = _lib
        .lookupFunction<WpResetToInheritedNative, WpResetToInheritedDart>(
            'WpResetToInherited');

    // Owner/Group
    setOwner =
        _lib.lookupFunction<WpSetOwnerNative, WpSetOwnerDart>('WpSetOwner');
    setGroup =
        _lib.lookupFunction<WpSetGroupNative, WpSetGroupDart>('WpSetGroup');
    takeOwnership = _lib
        .lookupFunction<WpTakeOwnershipNative, WpTakeOwnershipDart>(
            'WpTakeOwnership');

    // SID operations
    lookupSid =
        _lib.lookupFunction<WpLookupSidNative, WpLookupSidDart>('WpLookupSid');
    lookupAccountName = _lib
        .lookupFunction<WpLookupAccountNameNative, WpLookupAccountNameDart>(
            'WpLookupAccountName');
    getWellKnownSid = _lib
        .lookupFunction<WpGetWellKnownSidNative, WpGetWellKnownSidDart>(
            'WpGetWellKnownSid');
    isValidSid = _lib
        .lookupFunction<WpIsValidSidNative, WpIsValidSidDart>('WpIsValidSid');

    // Snapshot operations
    createSnapshot = _lib
        .lookupFunction<WpCreateSnapshotNative, WpCreateSnapshotDart>(
            'WpCreateSnapshot');
    restoreSnapshot = _lib
        .lookupFunction<WpRestoreSnapshotNative, WpRestoreSnapshotDart>(
            'WpRestoreSnapshot');
    saveSnapshotToFile = _lib
        .lookupFunction<WpSaveSnapshotToFileNative, WpSaveSnapshotToFileDart>(
            'WpSaveSnapshotToFile');
    loadSnapshotFromFile = _lib.lookupFunction<WpLoadSnapshotFromFileNative,
        WpLoadSnapshotFromFileDart>('WpLoadSnapshotFromFile');
    freeSnapshot = _lib
        .lookupFunction<WpFreeSnapshotNative, WpFreeSnapshotDart>(
            'WpFreeSnapshot');
    getSnapshotInfo = _lib
        .lookupFunction<WpGetSnapshotInfoNative, WpGetSnapshotInfoDart>(
            'WpGetSnapshotInfo');

    // Bulk operations
    bulkSetPermissions = _lib
        .lookupFunction<WpBulkSetPermissionsNative, WpBulkSetPermissionsDart>(
            'WpBulkSetPermissions');
    freeBulkResults = _lib
        .lookupFunction<WpFreeBulkResultsNative, WpFreeBulkResultsDart>(
            'WpFreeBulkResults');
  }
}
