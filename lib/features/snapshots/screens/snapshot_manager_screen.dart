/// Snapshot Manager Screen
///
/// Screen for managing permission snapshots and undo functionality.

import 'package:fluent_ui/fluent_ui.dart';

import '../../../core/models/permission_snapshot.dart';
import '../../../core/services/snapshot_service.dart';
import '../../../shared/theme/app_theme.dart';

class SnapshotManagerScreen extends StatefulWidget {
  const SnapshotManagerScreen({super.key});

  @override
  State<SnapshotManagerScreen> createState() => _SnapshotManagerScreenState();
}

class _SnapshotManagerScreenState extends State<SnapshotManagerScreen> {
  List<PermissionSnapshot> _snapshots = [];
  List<SnapshotFile> _savedFiles = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadSnapshots();
  }

  Future<void> _loadSnapshots() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      // Get in-memory snapshots
      _snapshots = List.from(SnapshotService.instance.history);

      // Get saved snapshot files
      _savedFiles = await SnapshotService.instance.listSavedSnapshots();

      setState(() => _isLoading = false);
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
        title: const Text('Snapshots'),
        commandBar: CommandBar(
          mainAxisAlignment: MainAxisAlignment.end,
          primaryItems: [
            CommandBarButton(
              icon: const Icon(FluentIcons.refresh),
              label: const Text('Refresh'),
              onPressed: _loadSnapshots,
            ),
            CommandBarButton(
              icon: const Icon(FluentIcons.delete),
              label: const Text('Clear All'),
              onPressed: _snapshots.isEmpty ? null : _clearAllSnapshots,
            ),
          ],
        ),
      ),
      content: _buildContent(context),
    );
  }

  Widget _buildContent(BuildContext context) {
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
            Text('Error: $_error'),
            const SizedBox(height: 16),
            Button(
              child: const Text('Retry'),
              onPressed: _loadSnapshots,
            ),
          ],
        ),
      );
    }

    if (_snapshots.isEmpty && _savedFiles.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              FluentIcons.history,
              size: 64,
              color: FluentTheme.of(context).inactiveColor,
            ),
            const SizedBox(height: 16),
            const Text(
              'No Snapshots',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Snapshots are created automatically before\npermission changes for easy undo.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: FluentTheme.of(context).inactiveColor,
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Info bar
          const InfoBar(
            title: Text('About Snapshots'),
            content: Text(
              'Snapshots capture the permission state before changes. '
              'Use them to undo unwanted modifications.',
            ),
            severity: InfoBarSeverity.info,
          ),
          const SizedBox(height: 16),

          // Recent snapshots (in-memory)
          if (_snapshots.isNotEmpty) ...[
            Text(
              'Recent Snapshots (Session)',
              style: FluentTheme.of(context).typography.subtitle,
            ),
            const SizedBox(height: 12),
            Expanded(
              flex: 2,
              child: _buildSnapshotList(context),
            ),
          ],

          // Saved snapshots (files)
          if (_savedFiles.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text(
              'Saved Snapshots',
              style: FluentTheme.of(context).typography.subtitle,
            ),
            const SizedBox(height: 12),
            Expanded(
              flex: 1,
              child: _buildSavedFilesList(context),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSnapshotList(BuildContext context) {
    return ListView.separated(
      itemCount: _snapshots.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final snapshot = _snapshots[index];
        return _SnapshotCard(
          snapshot: snapshot,
          onRestore: () => _restoreSnapshot(snapshot),
          onSave: () => _saveSnapshot(snapshot),
          onDelete: () => _deleteSnapshot(snapshot),
        );
      },
    );
  }

  Widget _buildSavedFilesList(BuildContext context) {
    return ListView.separated(
      itemCount: _savedFiles.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final file = _savedFiles[index];
        return _SavedSnapshotCard(
          file: file,
          onLoad: () => _loadSnapshotFile(file),
          onDelete: () => _deleteSnapshotFile(file),
        );
      },
    );
  }

  Future<void> _restoreSnapshot(PermissionSnapshot snapshot) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => ContentDialog(
        title: const Text('Restore Snapshot'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('This will restore permissions to the state when this snapshot was created.'),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Path: ${snapshot.path}'),
                    Text('Created: ${snapshot.formattedCreatedAt}'),
                    if (snapshot.description != null)
                      Text('Description: ${snapshot.description}'),
                  ],
                ),
              ),
            ),
          ],
        ),
        actions: [
          Button(
            child: const Text('Cancel'),
            onPressed: () => Navigator.pop(context, false),
          ),
          FilledButton(
            child: const Text('Restore'),
            onPressed: () => Navigator.pop(context, true),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await SnapshotService.instance.restoreSnapshot(snapshot.id);

      if (mounted) {
        displayInfoBar(
          context,
          builder: (context, close) => InfoBar(
            title: const Text('Restored'),
            content: const Text('Permissions have been restored successfully'),
            severity: InfoBarSeverity.success,
            action: IconButton(
              icon: const Icon(FluentIcons.clear),
              onPressed: close,
            ),
          ),
        );
      }

      _loadSnapshots();
    } catch (e) {
      if (mounted) {
        displayInfoBar(
          context,
          builder: (context, close) => InfoBar(
            title: const Text('Error'),
            content: Text('Failed to restore: $e'),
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

  Future<void> _saveSnapshot(PermissionSnapshot snapshot) async {
    try {
      final filePath = await SnapshotService.instance.saveSnapshotToFile(
        snapshot.id,
      );

      if (mounted) {
        displayInfoBar(
          context,
          builder: (context, close) => InfoBar(
            title: const Text('Saved'),
            content: Text('Snapshot saved to: $filePath'),
            severity: InfoBarSeverity.success,
            action: IconButton(
              icon: const Icon(FluentIcons.clear),
              onPressed: close,
            ),
          ),
        );
      }

      _loadSnapshots();
    } catch (e) {
      if (mounted) {
        displayInfoBar(
          context,
          builder: (context, close) => InfoBar(
            title: const Text('Error'),
            content: Text('Failed to save: $e'),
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

  void _deleteSnapshot(PermissionSnapshot snapshot) {
    SnapshotService.instance.deleteSnapshot(snapshot.id);
    _loadSnapshots();
  }

  Future<void> _loadSnapshotFile(SnapshotFile file) async {
    try {
      await SnapshotService.instance.loadSnapshotFromFile(file.filePath);
      _loadSnapshots();

      if (mounted) {
        displayInfoBar(
          context,
          builder: (context, close) => InfoBar(
            title: const Text('Loaded'),
            content: const Text('Snapshot loaded. You can now restore it.'),
            severity: InfoBarSeverity.success,
            action: IconButton(
              icon: const Icon(FluentIcons.clear),
              onPressed: close,
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        displayInfoBar(
          context,
          builder: (context, close) => InfoBar(
            title: const Text('Error'),
            content: Text('Failed to load: $e'),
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

  Future<void> _deleteSnapshotFile(SnapshotFile file) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => ContentDialog(
        title: const Text('Delete Saved Snapshot'),
        content: const Text(
          'Are you sure you want to delete this saved snapshot file? '
          'This action cannot be undone.',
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
            child: const Text('Delete'),
            onPressed: () => Navigator.pop(context, true),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await SnapshotService.instance.deleteSnapshotFile(file.filePath);
      _loadSnapshots();
    }
  }

  Future<void> _clearAllSnapshots() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => ContentDialog(
        title: const Text('Clear All Snapshots'),
        content: const Text(
          'Are you sure you want to clear all session snapshots? '
          'Saved snapshots on disk will not be affected.',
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
            child: const Text('Clear All'),
            onPressed: () => Navigator.pop(context, true),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      SnapshotService.instance.clearAll();
      _loadSnapshots();
    }
  }
}

/// Card widget for displaying a snapshot
class _SnapshotCard extends StatelessWidget {
  final PermissionSnapshot snapshot;
  final VoidCallback onRestore;
  final VoidCallback onSave;
  final VoidCallback onDelete;

  const _SnapshotCard({
    required this.snapshot,
    required this.onRestore,
    required this.onSave,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = FluentTheme.of(context);

    return Card(
      backgroundColor: snapshot.isRestored
          ? AppTheme.successColor.withOpacity(0.05)
          : null,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            // Icon
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: theme.accentColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                snapshot.isRestored
                    ? FluentIcons.check_mark
                    : FluentIcons.history,
                color: snapshot.isRestored
                    ? AppTheme.successColor
                    : theme.accentColor,
              ),
            ),
            const SizedBox(width: 12),

            // Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        snapshot.displayName,
                        style: theme.typography.bodyStrong,
                      ),
                      if (snapshot.isRestored) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.successColor.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'Restored',
                            style: theme.typography.caption?.copyWith(
                              color: AppTheme.successColor,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    snapshot.path,
                    style: theme.typography.caption,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    snapshot.relativeTime,
                    style: theme.typography.caption?.copyWith(
                      color: theme.inactiveColor,
                    ),
                  ),
                ],
              ),
            ),

            // Actions
            Row(
              children: [
                Button(
                  child: const Text('Restore'),
                  onPressed: onRestore,
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(FluentIcons.save, size: 16),
                  onPressed: onSave,
                ),
                IconButton(
                  icon: const Icon(FluentIcons.delete, size: 16),
                  onPressed: onDelete,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Card widget for displaying a saved snapshot file
class _SavedSnapshotCard extends StatelessWidget {
  final SnapshotFile file;
  final VoidCallback onLoad;
  final VoidCallback onDelete;

  const _SavedSnapshotCard({
    required this.file,
    required this.onLoad,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = FluentTheme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            // Icon
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: theme.inactiveColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(FluentIcons.page),
            ),
            const SizedBox(width: 12),

            // Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    file.fileName,
                    style: theme.typography.bodyStrong,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    file.targetPath,
                    style: theme.typography.caption,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),

            // Actions
            Row(
              children: [
                Button(
                  child: const Text('Load'),
                  onPressed: onLoad,
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(FluentIcons.delete, size: 16),
                  onPressed: onDelete,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
