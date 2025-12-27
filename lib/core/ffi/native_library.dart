/// Native library loader and manager
///
/// Handles loading and initialization of the WinPermit native DLL.

import 'dart:ffi';
import 'dart:io';
import 'package:ffi/ffi.dart';

import 'winpermit_bindings.dart';

/// Exception thrown when native library operations fail
class NativeLibraryException implements Exception {
  final String message;
  final String? details;

  NativeLibraryException(this.message, [this.details]);

  @override
  String toString() {
    if (details != null) {
      return 'NativeLibraryException: $message\nDetails: $details';
    }
    return 'NativeLibraryException: $message';
  }
}

/// Manages the native library lifecycle
class NativeLibrary {
  static NativeLibrary? _instance;
  static WinPermitBindings? _bindings;

  DynamicLibrary? _library;
  bool _initialized = false;

  NativeLibrary._();

  /// Get the singleton instance
  static NativeLibrary get instance {
    _instance ??= NativeLibrary._();
    return _instance!;
  }

  /// Get the FFI bindings
  static WinPermitBindings get bindings {
    if (_bindings == null) {
      throw NativeLibraryException('Native library not initialized');
    }
    return _bindings!;
  }

  /// Check if the library is initialized
  bool get isInitialized => _initialized;

  /// Check if running with elevated privileges
  bool get isElevated {
    if (!_initialized) return false;
    return _bindings!.isElevated() != 0;
  }

  /// Initialize the native library
  Future<void> initialize() async {
    if (_initialized) return;

    final libraryPath = _findLibraryPath();
    if (libraryPath == null) {
      throw NativeLibraryException(
        'Could not find winpermit_core.dll',
        'Searched in: ${_getSearchPaths().join(', ')}',
      );
    }

    try {
      _library = DynamicLibrary.open(libraryPath);
      _bindings = WinPermitBindings(_library!);

      // Initialize the native library
      final result = _bindings!.initialize();
      if (result != 0) {
        throw NativeLibraryException(
          'Failed to initialize native library',
          'Error code: $result',
        );
      }

      _initialized = true;
    } catch (e) {
      if (e is NativeLibraryException) rethrow;
      throw NativeLibraryException(
        'Failed to load native library',
        e.toString(),
      );
    }
  }

  /// Cleanup and release resources
  void cleanup() {
    if (_initialized && _bindings != null) {
      _bindings!.cleanup();
    }
    _initialized = false;
  }

  /// Get the last error message from the native library
  String getLastError() {
    if (!_initialized || _bindings == null) {
      return 'Native library not initialized';
    }
    final ptr = _bindings!.getLastErrorMessage();
    if (ptr == nullptr) return 'Unknown error';
    return ptr.toDartString();
  }

  /// Get error message for a specific error code
  String getErrorMessage(WpErrorCode code) {
    if (!_initialized || _bindings == null) {
      return code.message;
    }
    final ptr = _bindings!.getErrorMessage(code.value);
    if (ptr == nullptr) return code.message;
    return ptr.toDartString();
  }

  /// Find the native library path
  String? _findLibraryPath() {
    final searchPaths = _getSearchPaths();

    for (final path in searchPaths) {
      final file = File(path);
      if (file.existsSync()) {
        return path;
      }
    }

    return null;
  }

  /// Get list of paths to search for the native library
  List<String> _getSearchPaths() {
    final exeDir = File(Platform.resolvedExecutable).parent.path;
    final currentDir = Directory.current.path;

    return [
      // Same directory as executable
      '$exeDir\\winpermit_core.dll',
      // Runner directory (Flutter debug mode)
      '$exeDir\\..\\..\\..\\native\\build\\Release\\winpermit_core.dll',
      // Current working directory
      '$currentDir\\winpermit_core.dll',
      // Native build directory
      '$currentDir\\native\\build\\Release\\winpermit_core.dll',
      // Windows runner directory
      '$currentDir\\windows\\runner\\winpermit_core.dll',
      // Build output directory
      '$currentDir\\build\\windows\\x64\\runner\\Release\\winpermit_core.dll',
      '$currentDir\\build\\windows\\x64\\runner\\Debug\\winpermit_core.dll',
    ];
  }
}
