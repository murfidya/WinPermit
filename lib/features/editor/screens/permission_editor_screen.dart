/// Permission Editor Screen
///
/// Screen for viewing and editing file/folder permissions.

import 'package:fluent_ui/fluent_ui.dart';

import '../../../core/models/access_control_entry.dart';
import '../../../core/models/file_permission.dart';
import '../../../core/services/permission_service.dart';
import '../../../core/services/snapshot_service.dart';
import '../../../shared/widgets/ace_card.dart';
import '../../../shared/theme/app_theme.dart';
import '../widgets/add_permission_dialog.dart';

class PermissionEditorScreen extends StatefulWidget {
  final String? path;
  final bool isElevated;

  const PermissionEditorScreen({
    super.key,
    this.path,
    this.isElevated = false,
  });

  @override
  State<PermissionEditorScreen> createState() => _PermissionEditorScreenState();
}

class _PermissionEditorScreenState extends State<PermissionEditorScreen> {
  FilePermission? _permission;
  bool _isLoading = false;
  String? _error;
  bool _hasChanges = false;
  List<AccessControlEntry> _pendingEntries = [];

  @override
  void didUpdateWidget(PermissionEditorScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.path != oldWidget.path) {
      _loadPermissions();
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.path != null) {
      _loadPermissions();
    }
  }

  Future<void> _loadPermissions() async {
    if (widget.path == null) return;

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final permission = await PermissionService.instance.getPermissions(
        widget.path!,
      );
      setState(() {
        _permission = permission;
        _pendingEntries = List.from(permission.entries);
        _isLoading = false;
        _hasChanges = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ScaffoldPage(
      header: PageHeader(
        title: const Text('Permission Editor'),
        commandBar: CommandBar(
          mainAxisAlignment: MainAxisAlignment.end,
          primaryItems: [
            CommandBarButton(
              icon: const Icon(FluentIcons.refresh),
              label: const Text('Refresh'),
              onPressed: _loadPermissions,
            ),
            const CommandBarSeparator(),
            CommandBarButton(
              icon: const Icon(FluentIcons.add),
              label: const Text('Add'),
              onPressed: widget.path != null ? _showAddPermissionDialog : null,
            ),
            CommandBarButton(
              icon: const Icon(FluentIcons.save),
              label: const Text('Apply'),
              onPressed: _hasChanges ? _applyChanges : null,
            ),
          ],
        ),
      ),
      content: _buildContent(context),
    );
  }

  Widget _buildContent(BuildContext context) {
    if (widget.path == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              FluentIcons.permissions,
              size: 64,
              color: FluentTheme.of(context).inactiveColor,
            ),
            const SizedBox(height: 16),
            const Text(
              'Select a file or folder to view permissions',
              style: TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 8),
            Text(
              'Use the browser to select an item',
              style: TextStyle(
                color: FluentTheme.of(context).inactiveColor,
              ),
            ),
          ],
        ),
      );
    }

    if (_isLoading) {
      return const Center(child: ProgressRing());
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              FluentIcons.error_badge,
              size: 48,
              color: Color(0xFFE81123),
            ),
            const SizedBox(height: 16),
            const Text(
              'Error loading permissions',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Container(
              constraints: const BoxConstraints(maxWidth: 500),
              child: Text(
                _error!,
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 16),
            if (!widget.isElevated)
              const InfoBar(
                title: Text('Tip'),
                content: Text(
                  'Try running as Administrator for full access',
                ),
                severity: InfoBarSeverity.info,
              ),
          ],
        ),
      );
    }

    if (_permission == null) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Path info
          _buildPathInfo(context),
          const SizedBox(height: 16),

          // Owner info
          _buildOwnerInfo(context),
          const SizedBox(height: 16),

          // Unsaved changes warning
          if (_hasChanges)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: InfoBar(
                title: const Text('Unsaved Changes'),
                content: const Text(
                  'You have pending permission changes. Click "Apply" to save.',
                ),
                severity: InfoBarSeverity.warning,
                action: Button(
                  child: const Text('Discard'),
                  onPressed: () {
                    setState(() {
                      _pendingEntries = List.from(_permission!.entries);
                      _hasChanges = false;
                    });
                  },
                ),
              ),
            ),

          // Permission entries header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Permission Entries',
                style: FluentTheme.of(context).typography.subtitle,
              ),
              Row(
                children: [
                  _buildLegend(context),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Permission entries list
          Expanded(
            child: _buildPermissionList(context),
          ),
        ],
      ),
    );
  }

  Widget _buildPathInfo(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const Icon(FluentIcons.folder, size: 32),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Path',
                    style: FluentTheme.of(context).typography.caption,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    widget.path!,
                    style: FluentTheme.of(context).typography.body,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOwnerInfo(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(FluentIcons.contact, size: 16),
                      const SizedBox(width: 8),
                      Text(
                        'Owner',
                        style: FluentTheme.of(context).typography.caption,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _permission!.owner.displayName,
                    style: FluentTheme.of(context).typography.bodyStrong,
                  ),
                  Text(
                    _permission!.owner.sid,
                    style: FluentTheme.of(context).typography.caption,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(FluentIcons.group, size: 16),
                      const SizedBox(width: 8),
                      Text(
                        'Group',
                        style: FluentTheme.of(context).typography.caption,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _permission!.group.displayName.isNotEmpty
                        ? _permission!.group.displayName
                        : 'N/A',
                    style: FluentTheme.of(context).typography.bodyStrong,
                  ),
                  if (_permission!.group.sid.isNotEmpty)
                    Text(
                      _permission!.group.sid,
                      style: FluentTheme.of(context).typography.caption,
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLegend(BuildContext context) {
    return Row(
      children: [
        _legendItem(context, AppTheme.allowColor, 'Allow'),
        const SizedBox(width: 12),
        _legendItem(context, AppTheme.denyColor, 'Deny'),
        const SizedBox(width: 12),
        _legendItem(context, AppTheme.inheritedColor, 'Inherited'),
      ],
    );
  }

  Widget _legendItem(BuildContext context, Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: FluentTheme.of(context).typography.caption,
        ),
      ],
    );
  }

  Widget _buildPermissionList(BuildContext context) {
    if (_pendingEntries.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              FluentIcons.permissions,
              size: 48,
              color: FluentTheme.of(context).inactiveColor,
            ),
            const SizedBox(height: 16),
            const Text('No permission entries'),
            const SizedBox(height: 8),
            Button(
              child: const Text('Add Permission'),
              onPressed: _showAddPermissionDialog,
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      itemCount: _pendingEntries.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final entry = _pendingEntries[index];
        return AceCard(
          entry: entry,
          onEdit: entry.isInherited
              ? null
              : () => _showEditPermissionDialog(index),
          onRemove: entry.isInherited
              ? null
              : () => _removeEntry(index),
        );
      },
    );
  }

  void _showAddPermissionDialog() {
    showDialog(
      context: context,
      builder: (context) => AddPermissionDialog(
        onAdd: (entry) {
          setState(() {
            _pendingEntries.add(entry);
            _hasChanges = true;
          });
        },
      ),
    );
  }

  void _showEditPermissionDialog(int index) {
    final entry = _pendingEntries[index];
    showDialog(
      context: context,
      builder: (context) => AddPermissionDialog(
        initialEntry: entry,
        onAdd: (newEntry) {
          setState(() {
            _pendingEntries[index] = newEntry;
            _hasChanges = true;
          });
        },
      ),
    );
  }

  void _removeEntry(int index) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => ContentDialog(
        title: const Text('Remove Permission'),
        content: Text(
          'Are you sure you want to remove permissions for "${_pendingEntries[index].displayName}"?',
        ),
        actions: [
          Button(
            child: const Text('Cancel'),
            onPressed: () => Navigator.pop(context, false),
          ),
          FilledButton(
            style: ButtonStyle(
              backgroundColor: WidgetStateProperty.all(AppTheme.errorColor),
            ),
            child: const Text('Remove'),
            onPressed: () => Navigator.pop(context, true),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      setState(() {
        _pendingEntries.removeAt(index);
        _hasChanges = true;
      });
    }
  }

  Future<void> _applyChanges() async {
    // Create snapshot before applying
    try {
      await SnapshotService.instance.createSnapshot(
        widget.path!,
        description: 'Before permission change',
      );
    } catch (e) {
      // Snapshot failed, but continue with changes
    }

    setState(() => _isLoading = true);

    try {
      // Get only explicit entries (non-inherited)
      final explicitEntries = _pendingEntries
          .where((e) => !e.isInherited)
          .toList();

      await PermissionService.instance.setPermissions(
        widget.path!,
        explicitEntries,
        replaceExisting: true,
      );

      // Reload permissions
      await _loadPermissions();

      if (mounted) {
        displayInfoBar(
          context,
          builder: (context, close) => InfoBar(
            title: const Text('Success'),
            content: const Text('Permissions applied successfully'),
            severity: InfoBarSeverity.success,
            action: IconButton(
              icon: const Icon(FluentIcons.clear),
              onPressed: close,
            ),
          ),
        );
      }
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });

      if (mounted) {
        displayInfoBar(
          context,
          builder: (context, close) => InfoBar(
            title: const Text('Error'),
            content: Text('Failed to apply permissions: $e'),
            severity: InfoBarSeverity.error,
            action: IconButton(
              icon: const Icon(FluentIcons.clear),
              onPressed: close,
            ),
          ),
        );
      }
    }
  }
}
