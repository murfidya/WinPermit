/// Add Permission Dialog
///
/// Dialog for adding or editing permission entries.

import 'package:fluent_ui/fluent_ui.dart';

import '../../../core/models/access_control_entry.dart';
import '../../../core/services/sid_resolver_service.dart';
import '../../../core/ffi/winpermit_bindings.dart';

class AddPermissionDialog extends StatefulWidget {
  final AccessControlEntry? initialEntry;
  final Function(AccessControlEntry) onAdd;

  const AddPermissionDialog({
    super.key,
    this.initialEntry,
    required this.onAdd,
  });

  @override
  State<AddPermissionDialog> createState() => _AddPermissionDialogState();
}

class _AddPermissionDialogState extends State<AddPermissionDialog> {
  final _accountController = TextEditingController();
  final _sidController = TextEditingController();

  bool _useWellKnown = true;
  WellKnownSid? _selectedWellKnown;
  List<WellKnownSid> _wellKnownSids = [];
  bool _loadingWellKnown = true;

  AceType _aceType = AceType.accessAllowed;
  AccessLevel _accessLevel = AccessLevel.readExecute;
  int _customAccessMask = accessRead;

  bool _objectInherit = true;
  bool _containerInherit = true;
  bool _inheritOnly = false;

  bool _isResolving = false;
  String? _resolvedSid;
  String? _resolveError;

  @override
  void initState() {
    super.initState();
    _loadWellKnownSids();

    if (widget.initialEntry != null) {
      final entry = widget.initialEntry!;
      _aceType = entry.aceType;
      _accessLevel = entry.accessLevel;
      _customAccessMask = entry.accessMask;
      _objectInherit = entry.aceFlags.objectInherit;
      _containerInherit = entry.aceFlags.containerInherit;
      _inheritOnly = entry.aceFlags.inheritOnly;
      _sidController.text = entry.sid;
      _accountController.text = entry.accountName;
      _useWellKnown = false;
      _resolvedSid = entry.sid;
    }
  }

  Future<void> _loadWellKnownSids() async {
    try {
      final sids = await SidResolverService.instance.getAllWellKnownSids();
      setState(() {
        _wellKnownSids = sids;
        _loadingWellKnown = false;
        if (_wellKnownSids.isNotEmpty && _selectedWellKnown == null) {
          _selectedWellKnown = _wellKnownSids.first;
        }
      });
    } catch (e) {
      setState(() => _loadingWellKnown = false);
    }
  }

  @override
  void dispose() {
    _accountController.dispose();
    _sidController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.initialEntry != null;

    return ContentDialog(
      title: Text(isEditing ? 'Edit Permission' : 'Add Permission'),
      constraints: const BoxConstraints(maxWidth: 500),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Principal selection
            Text(
              'Principal (User or Group)',
              style: FluentTheme.of(context).typography.bodyStrong,
            ),
            const SizedBox(height: 8),

            // Toggle between well-known and custom
            Row(
              children: [
                Expanded(
                  child: RadioButton(
                    checked: _useWellKnown,
                    content: const Text('Well-known'),
                    onChanged: (value) {
                      setState(() {
                        _useWellKnown = true;
                        _resolvedSid = _selectedWellKnown?.sid;
                        _resolveError = null;
                      });
                    },
                  ),
                ),
                Expanded(
                  child: RadioButton(
                    checked: !_useWellKnown,
                    content: const Text('Custom'),
                    onChanged: (value) {
                      setState(() {
                        _useWellKnown = false;
                        _resolvedSid = null;
                      });
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Well-known SID selector
            if (_useWellKnown)
              _buildWellKnownSelector()
            else
              _buildCustomPrincipalInput(),

            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 16),

            // Access type
            Text(
              'Access Type',
              style: FluentTheme.of(context).typography.bodyStrong,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: RadioButton(
                    checked: _aceType == AceType.accessAllowed,
                    content: const Text('Allow'),
                    onChanged: (value) {
                      setState(() => _aceType = AceType.accessAllowed);
                    },
                  ),
                ),
                Expanded(
                  child: RadioButton(
                    checked: _aceType == AceType.accessDenied,
                    content: const Text('Deny'),
                    onChanged: (value) {
                      setState(() => _aceType = AceType.accessDenied);
                    },
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Permission level
            Text(
              'Permission Level',
              style: FluentTheme.of(context).typography.bodyStrong,
            ),
            const SizedBox(height: 8),
            ComboBox<AccessLevel>(
              value: _accessLevel,
              items: AccessLevel.values.map((level) {
                return ComboBoxItem(
                  value: level,
                  child: Text(level.displayName),
                );
              }).toList(),
              onChanged: (value) {
                if (value != null) {
                  setState(() {
                    _accessLevel = value;
                    if (value != AccessLevel.custom) {
                      _customAccessMask = value.accessMask;
                    }
                  });
                }
              },
              isExpanded: true,
            ),

            if (_accessLevel == AccessLevel.custom) ...[
              const SizedBox(height: 8),
              TextBox(
                placeholder: 'Access mask (hex)',
                controller: TextEditingController(
                  text: '0x${_customAccessMask.toRadixString(16).toUpperCase()}',
                ),
                onChanged: (value) {
                  try {
                    if (value.startsWith('0x')) {
                      _customAccessMask = int.parse(value.substring(2), radix: 16);
                    } else {
                      _customAccessMask = int.parse(value);
                    }
                  } catch (_) {}
                },
              ),
            ],

            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 16),

            // Inheritance options
            Text(
              'Applies to',
              style: FluentTheme.of(context).typography.bodyStrong,
            ),
            const SizedBox(height: 8),
            Checkbox(
              checked: !_inheritOnly,
              content: const Text('This folder'),
              onChanged: (value) {
                setState(() => _inheritOnly = !(value ?? false));
              },
            ),
            Checkbox(
              checked: _containerInherit,
              content: const Text('Subfolders'),
              onChanged: (value) {
                setState(() => _containerInherit = value ?? false);
              },
            ),
            Checkbox(
              checked: _objectInherit,
              content: const Text('Files'),
              onChanged: (value) {
                setState(() => _objectInherit = value ?? false);
              },
            ),
          ],
        ),
      ),
      actions: [
        Button(
          child: const Text('Cancel'),
          onPressed: () => Navigator.pop(context),
        ),
        FilledButton(
          onPressed: _canSubmit() ? _submit : null,
          child: Text(isEditing ? 'Save' : 'Add'),
        ),
      ],
    );
  }

  Widget _buildWellKnownSelector() {
    if (_loadingWellKnown) {
      return const Center(child: ProgressRing());
    }

    if (_wellKnownSids.isEmpty) {
      return const Text('Failed to load well-known SIDs');
    }

    return ComboBox<WellKnownSid>(
      value: _selectedWellKnown,
      items: _wellKnownSids.map((sid) {
        return ComboBoxItem(
          value: sid,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(sid.name),
              Text(
                sid.description,
                style: FluentTheme.of(context).typography.caption,
              ),
            ],
          ),
        );
      }).toList(),
      onChanged: (value) {
        setState(() {
          _selectedWellKnown = value;
          _resolvedSid = value?.sid;
        });
      },
      isExpanded: true,
    );
  }

  Widget _buildCustomPrincipalInput() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextBox(
          controller: _accountController,
          placeholder: 'Account name (e.g., DOMAIN\\Username)',
          onChanged: (value) {
            setState(() {
              _resolvedSid = null;
              _resolveError = null;
            });
          },
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Button(
                onPressed: _isResolving ? null : _resolveAccountName,
                child: _isResolving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: ProgressRing(strokeWidth: 2),
                      )
                    : const Text('Resolve'),
              ),
            ),
            const SizedBox(width: 8),
            const Text('or'),
            const SizedBox(width: 8),
            Expanded(
              child: TextBox(
                controller: _sidController,
                placeholder: 'SID (S-1-...)',
                onChanged: (value) {
                  if (SidResolverService.instance.isValidSid(value)) {
                    setState(() {
                      _resolvedSid = value;
                      _resolveError = null;
                    });
                  }
                },
              ),
            ),
          ],
        ),
        if (_resolvedSid != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: InfoBar(
              title: const Text('Resolved'),
              content: Text(_resolvedSid!),
              severity: InfoBarSeverity.success,
            ),
          ),
        if (_resolveError != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: InfoBar(
              title: const Text('Error'),
              content: Text(_resolveError!),
              severity: InfoBarSeverity.error,
            ),
          ),
      ],
    );
  }

  Future<void> _resolveAccountName() async {
    final name = _accountController.text.trim();
    if (name.isEmpty) return;

    setState(() {
      _isResolving = true;
      _resolveError = null;
    });

    try {
      final sid = await SidResolverService.instance.lookupAccountName(name);
      setState(() {
        _resolvedSid = sid;
        _isResolving = false;
        if (sid == null) {
          _resolveError = 'Could not resolve account name';
        }
      });
    } catch (e) {
      setState(() {
        _isResolving = false;
        _resolveError = e.toString();
      });
    }
  }

  bool _canSubmit() {
    if (_useWellKnown) {
      return _selectedWellKnown?.sid != null;
    }
    return _resolvedSid != null;
  }

  void _submit() {
    final sid = _useWellKnown ? _selectedWellKnown!.sid! : _resolvedSid!;
    final accountName = _useWellKnown
        ? _selectedWellKnown!.name
        : _accountController.text.trim();

    final entry = AccessControlEntry(
      sid: sid,
      accountName: accountName,
      domainName: '',
      accessMask: _accessLevel == AccessLevel.custom
          ? _customAccessMask
          : _accessLevel.accessMask,
      aceType: _aceType,
      aceFlags: AceFlags(
        objectInherit: _objectInherit,
        containerInherit: _containerInherit,
        inheritOnly: _inheritOnly,
      ),
    );

    widget.onAdd(entry);
    Navigator.pop(context);
  }
}
