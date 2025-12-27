/// Permission Templates
///
/// Predefined permission configurations for common use cases.

import '../models/access_control_entry.dart';
import '../ffi/winpermit_bindings.dart';

/// A predefined permission template
class PermissionTemplate {
  final String name;
  final String description;
  final List<TemplateEntry> entries;

  const PermissionTemplate({
    required this.name,
    required this.description,
    required this.entries,
  });
}

/// An entry in a permission template
class TemplateEntry {
  final int wellKnownSidType;
  final String sidName;
  final int accessMask;
  final AceType aceType;
  final bool objectInherit;
  final bool containerInherit;

  const TemplateEntry({
    required this.wellKnownSidType,
    required this.sidName,
    required this.accessMask,
    this.aceType = AceType.accessAllowed,
    this.objectInherit = true,
    this.containerInherit = true,
  });
}

/// Built-in permission templates
class PermissionTemplates {
  /// Read-only access for Everyone
  static const readOnlyEveryone = PermissionTemplate(
    name: 'Read-Only (Everyone)',
    description: 'Allow read access to all users',
    entries: [
      TemplateEntry(
        wellKnownSidType: sidTypeWorld,
        sidName: 'Everyone',
        accessMask: accessRead,
      ),
    ],
  );

  /// Full control for Administrators, read for Users
  static const standardFolder = PermissionTemplate(
    name: 'Standard Folder',
    description: 'Full control for Admins, read/execute for Users',
    entries: [
      TemplateEntry(
        wellKnownSidType: sidTypeBuiltinAdministrators,
        sidName: 'Administrators',
        accessMask: accessFullControl,
      ),
      TemplateEntry(
        wellKnownSidType: sidTypeBuiltinUsers,
        sidName: 'Users',
        accessMask: accessReadExecute,
      ),
    ],
  );

  /// Private folder - only owner has access
  static const privateFolder = PermissionTemplate(
    name: 'Private',
    description: 'Only the owner and SYSTEM have access',
    entries: [
      TemplateEntry(
        wellKnownSidType: sidTypeLocalSystem,
        sidName: 'SYSTEM',
        accessMask: accessFullControl,
      ),
      TemplateEntry(
        wellKnownSidType: sidTypeBuiltinAdministrators,
        sidName: 'Administrators',
        accessMask: accessFullControl,
      ),
    ],
  );

  /// Shared folder - users can read/write
  static const sharedFolder = PermissionTemplate(
    name: 'Shared Folder',
    description: 'Administrators have full control, users can modify',
    entries: [
      TemplateEntry(
        wellKnownSidType: sidTypeBuiltinAdministrators,
        sidName: 'Administrators',
        accessMask: accessFullControl,
      ),
      TemplateEntry(
        wellKnownSidType: sidTypeAuthenticatedUser,
        sidName: 'Authenticated Users',
        accessMask: accessModify,
      ),
    ],
  );

  /// Web folder - for web server content
  static const webFolder = PermissionTemplate(
    name: 'Web Content',
    description: 'Suitable for web server document roots',
    entries: [
      TemplateEntry(
        wellKnownSidType: sidTypeBuiltinAdministrators,
        sidName: 'Administrators',
        accessMask: accessFullControl,
      ),
      TemplateEntry(
        wellKnownSidType: sidTypeLocalSystem,
        sidName: 'SYSTEM',
        accessMask: accessFullControl,
      ),
      TemplateEntry(
        wellKnownSidType: sidTypeBuiltinUsers,
        sidName: 'Users',
        accessMask: accessRead,
      ),
    ],
  );

  /// List of all templates
  static const List<PermissionTemplate> all = [
    readOnlyEveryone,
    standardFolder,
    privateFolder,
    sharedFolder,
    webFolder,
  ];
}
