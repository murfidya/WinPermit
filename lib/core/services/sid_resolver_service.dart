/// SID Resolver Service
///
/// Handles translation between SIDs and account names.

import 'dart:ffi';
import 'package:ffi/ffi.dart';

import '../ffi/native_library.dart';
import '../ffi/winpermit_bindings.dart';

/// Represents a resolved SID with account information
class ResolvedSid {
  final String sid;
  final String accountName;
  final String domainName;
  final bool isValid;

  const ResolvedSid({
    required this.sid,
    required this.accountName,
    required this.domainName,
    this.isValid = true,
  });

  /// Get display name (DOMAIN\Account)
  String get displayName {
    if (domainName.isNotEmpty && accountName.isNotEmpty) {
      return '$domainName\\$accountName';
    }
    if (accountName.isNotEmpty) {
      return accountName;
    }
    return sid;
  }

  factory ResolvedSid.invalid(String sid) {
    return ResolvedSid(
      sid: sid,
      accountName: sid,
      domainName: '',
      isValid: false,
    );
  }
}

/// Well-known SID information
class WellKnownSid {
  final int sidType;
  final String name;
  final String description;
  final String? sid;

  const WellKnownSid({
    required this.sidType,
    required this.name,
    required this.description,
    this.sid,
  });
}

/// Common well-known SIDs
class WellKnownSids {
  static const everyone = WellKnownSid(
    sidType: 1, // WinWorldSid
    name: 'Everyone',
    description: 'All users',
  );

  static const authenticatedUsers = WellKnownSid(
    sidType: 17, // WinAuthenticatedUserSid
    name: 'Authenticated Users',
    description: 'Users who have authenticated',
  );

  static const administrators = WellKnownSid(
    sidType: 26, // WinBuiltinAdministratorsSid
    name: 'Administrators',
    description: 'Built-in Administrators group',
  );

  static const users = WellKnownSid(
    sidType: 27, // WinBuiltinUsersSid
    name: 'Users',
    description: 'Built-in Users group',
  );

  static const system = WellKnownSid(
    sidType: 22, // WinLocalSystemSid
    name: 'SYSTEM',
    description: 'Local System account',
  );

  static const creatorOwner = WellKnownSid(
    sidType: 3, // WinCreatorOwnerSid
    name: 'CREATOR OWNER',
    description: 'Placeholder for object creator',
  );

  static const List<WellKnownSid> all = [
    everyone,
    authenticatedUsers,
    administrators,
    users,
    system,
    creatorOwner,
  ];
}

/// Service for resolving SIDs to account names and vice versa
class SidResolverService {
  static SidResolverService? _instance;

  // Cache for resolved SIDs
  final Map<String, ResolvedSid> _cache = {};

  // Cache for well-known SID strings
  final Map<int, String> _wellKnownSidCache = {};

  SidResolverService._();

  /// Get the singleton instance
  static SidResolverService get instance {
    _instance ??= SidResolverService._();
    return _instance!;
  }

  /// Get the FFI bindings
  WinPermitBindings get _bindings => NativeLibrary.bindings;

  /// Resolve a SID string to account information
  Future<ResolvedSid> resolveSid(String sidString) async {
    // Check cache first
    if (_cache.containsKey(sidString)) {
      return _cache[sidString]!;
    }

    final sidPtr = sidString.toNativeUtf16();
    final accountNamePtr = calloc<Uint16>(wpMaxAccountName);
    final domainNamePtr = calloc<Uint16>(wpMaxDomainName);

    try {
      final result = _bindings.lookupSid(
        sidPtr,
        accountNamePtr.cast(),
        wpMaxAccountName,
        domainNamePtr.cast(),
        wpMaxDomainName,
      );

      ResolvedSid resolved;
      if (result == WpErrorCode.success.value) {
        resolved = ResolvedSid(
          sid: sidString,
          accountName: _readUtf16(accountNamePtr, wpMaxAccountName),
          domainName: _readUtf16(domainNamePtr, wpMaxDomainName),
        );
      } else {
        resolved = ResolvedSid.invalid(sidString);
      }

      // Cache the result
      _cache[sidString] = resolved;
      return resolved;
    } finally {
      calloc.free(sidPtr);
      calloc.free(accountNamePtr);
      calloc.free(domainNamePtr);
    }
  }

  /// Lookup SID string from account name
  Future<String?> lookupAccountName(
    String accountName, {
    String? systemName,
  }) async {
    final systemPtr = systemName?.toNativeUtf16() ?? nullptr;
    final accountPtr = accountName.toNativeUtf16();
    final sidStringPtr = calloc<Uint16>(wpMaxSidString);

    try {
      final result = _bindings.lookupAccountName(
        systemPtr,
        accountPtr,
        sidStringPtr.cast(),
        wpMaxSidString,
      );

      if (result == WpErrorCode.success.value) {
        return _readUtf16(sidStringPtr, wpMaxSidString);
      }
      return null;
    } finally {
      if (systemPtr != nullptr) calloc.free(systemPtr);
      calloc.free(accountPtr);
      calloc.free(sidStringPtr);
    }
  }

  /// Get a well-known SID string
  Future<String?> getWellKnownSid(int sidType) async {
    // Check cache
    if (_wellKnownSidCache.containsKey(sidType)) {
      return _wellKnownSidCache[sidType];
    }

    final sidStringPtr = calloc<Uint16>(wpMaxSidString);

    try {
      final result = _bindings.getWellKnownSid(
        sidType,
        sidStringPtr.cast(),
        wpMaxSidString,
      );

      if (result == WpErrorCode.success.value) {
        final sid = _readUtf16(sidStringPtr, wpMaxSidString);
        _wellKnownSidCache[sidType] = sid;
        return sid;
      }
      return null;
    } finally {
      calloc.free(sidStringPtr);
    }
  }

  /// Get well-known SID with full information
  Future<WellKnownSid?> getWellKnownSidInfo(WellKnownSid template) async {
    final sid = await getWellKnownSid(template.sidType);
    if (sid == null) return null;

    return WellKnownSid(
      sidType: template.sidType,
      name: template.name,
      description: template.description,
      sid: sid,
    );
  }

  /// Get all well-known SIDs with their actual SID strings
  Future<List<WellKnownSid>> getAllWellKnownSids() async {
    final results = <WellKnownSid>[];

    for (final template in WellKnownSids.all) {
      final resolved = await getWellKnownSidInfo(template);
      if (resolved != null) {
        results.add(resolved);
      }
    }

    return results;
  }

  /// Validate a SID string
  bool isValidSid(String sidString) {
    final sidPtr = sidString.toNativeUtf16();
    try {
      return _bindings.isValidSid(sidPtr) != 0;
    } finally {
      calloc.free(sidPtr);
    }
  }

  /// Clear the cache
  void clearCache() {
    _cache.clear();
  }

  /// Read UTF-16 string from pointer
  String _readUtf16(Pointer<Uint16> ptr, int maxLength) {
    final units = <int>[];
    for (var i = 0; i < maxLength; i++) {
      final char = ptr[i];
      if (char == 0) break;
      units.add(char);
    }
    return String.fromCharCodes(units);
  }
}
