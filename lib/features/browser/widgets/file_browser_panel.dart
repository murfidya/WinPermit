/// File Browser Panel
///
/// Panel for browsing the file system and selecting files/folders.

import 'dart:io';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;

import '../../../shared/widgets/file_browser_tree.dart';

class FileBrowserPanel extends StatefulWidget {
  final String? selectedPath;
  final Function(String path)? onPathSelected;
  final Function(String path)? onEditPermissions;

  const FileBrowserPanel({
    super.key,
    this.selectedPath,
    this.onPathSelected,
    this.onEditPermissions,
  });

  @override
  State<FileBrowserPanel> createState() => _FileBrowserPanelState();
}

class _FileBrowserPanelState extends State<FileBrowserPanel> {
  final _pathController = TextEditingController();
  List<FileSystemEntity> _currentContents = [];
  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.selectedPath != null) {
      _pathController.text = widget.selectedPath!;
      _loadContents(widget.selectedPath!);
    }
  }

  @override
  void didUpdateWidget(FileBrowserPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedPath != oldWidget.selectedPath &&
        widget.selectedPath != null) {
      _pathController.text = widget.selectedPath!;
      _loadContents(widget.selectedPath!);
    }
  }

  @override
  void dispose() {
    _pathController.dispose();
    super.dispose();
  }

  Future<void> _loadContents(String path) async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final entity = FileSystemEntity.typeSync(path);

      if (entity == FileSystemEntityType.directory) {
        final dir = Directory(path);
        final contents = await dir.list().toList();

        contents.sort((a, b) {
          final aIsDir = a is Directory;
          final bIsDir = b is Directory;
          if (aIsDir != bIsDir) return aIsDir ? -1 : 1;
          return p.basename(a.path).toLowerCase().compareTo(
                p.basename(b.path).toLowerCase(),
              );
        });

        setState(() {
          _currentContents = contents;
          _isLoading = false;
        });
      } else {
        final parentPath = p.dirname(path);
        await _loadContents(parentPath);
      }
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = FluentTheme.of(context);

    return Row(
      children: [
        // Left: Folder tree
        Container(
          width: 260,
          decoration: BoxDecoration(
            color: theme.cardColor,
            border: Border(
              right: BorderSide(
                color: theme.inactiveColor.withValues(alpha: 0.1),
              ),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: FilledButton(
                  onPressed: _pickFolder,
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(FluentIcons.folder_open, size: 14),
                      SizedBox(width: 8),
                      Text('Open Folder'),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: FileBrowserTree(
                  selectedPath: widget.selectedPath,
                  onPathSelected: widget.onPathSelected,
                  showFiles: false,
                ),
              ),
            ],
          ),
        ),

        // Right: Contents
        Expanded(
          child: Column(
            children: [
              _buildPathBar(theme),
              Expanded(child: _buildContentsView(theme)),
              if (widget.selectedPath != null) _buildBottomBar(theme),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPathBar(FluentThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.cardColor,
        border: Border(
          bottom: BorderSide(
            color: theme.inactiveColor.withValues(alpha: 0.1),
          ),
        ),
      ),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(FluentIcons.back, size: 14),
            onPressed: widget.selectedPath != null
                ? () {
                    final parent = p.dirname(widget.selectedPath!);
                    if (parent != widget.selectedPath) {
                      widget.onPathSelected?.call(parent);
                    }
                  }
                : null,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextBox(
              controller: _pathController,
              placeholder: 'Enter path...',
              style: theme.typography.body,
              onSubmitted: (value) {
                if (value.isNotEmpty) {
                  widget.onPathSelected?.call(value);
                }
              },
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: const Icon(FluentIcons.refresh, size: 14),
            onPressed: widget.selectedPath != null
                ? () => _loadContents(widget.selectedPath!)
                : null,
          ),
        ],
      ),
    );
  }

  Widget _buildContentsView(FluentThemeData theme) {
    if (widget.selectedPath == null) {
      return _buildEmptyState(
        theme,
        FluentIcons.folder_open,
        'Select a folder',
        'Choose a folder from the left panel or click "Open Folder"',
      );
    }

    if (_isLoading) {
      return const Center(child: ProgressRing());
    }

    if (_error != null) {
      return _buildEmptyState(
        theme,
        FluentIcons.error_badge,
        'Error',
        _error!,
        isError: true,
      );
    }

    if (_currentContents.isEmpty) {
      return _buildEmptyState(
        theme,
        FluentIcons.folder,
        'Empty folder',
        'This folder has no contents',
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: _currentContents.length,
      itemBuilder: (context, index) {
        final entity = _currentContents[index];
        final name = p.basename(entity.path);
        final isDir = entity is Directory;
        final isSelected = entity.path == widget.selectedPath;

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          child: ListTile.selectable(
            selected: isSelected,
            leading: Icon(
              isDir ? FluentIcons.folder : FluentIcons.page,
              size: 20,
              color: isDir ? const Color(0xFFE8A838) : theme.inactiveColor,
            ),
            title: Text(name, style: theme.typography.body),
            onPressed: () {
              widget.onPathSelected?.call(entity.path);
              if (isDir) _loadContents(entity.path);
            },
          ),
        );
      },
    );
  }

  Widget _buildEmptyState(
    FluentThemeData theme,
    IconData icon,
    String title,
    String subtitle, {
    bool isError = false,
  }) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 48,
            color: isError ? const Color(0xFFDC3545) : theme.inactiveColor,
          ),
          const SizedBox(height: 16),
          Text(title, style: theme.typography.bodyStrong),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: theme.typography.caption?.copyWith(
              color: theme.inactiveColor,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildBottomBar(FluentThemeData theme) {
    final isDir = FileSystemEntity.isDirectorySync(widget.selectedPath!);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.cardColor,
        border: Border(
          top: BorderSide(
            color: theme.inactiveColor.withValues(alpha: 0.1),
          ),
        ),
      ),
      child: Row(
        children: [
          Icon(
            isDir ? FluentIcons.folder : FluentIcons.page,
            size: 18,
            color: isDir ? const Color(0xFFE8A838) : theme.inactiveColor,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  p.basename(widget.selectedPath!),
                  style: theme.typography.bodyStrong,
                ),
                Text(
                  widget.selectedPath!,
                  style: theme.typography.caption?.copyWith(
                    color: theme.inactiveColor,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          FilledButton(
            onPressed: () => widget.onEditPermissions?.call(widget.selectedPath!),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(FluentIcons.permissions, size: 12),
                SizedBox(width: 6),
                Text('Edit Permissions'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickFolder() async {
    final result = await FilePicker.platform.getDirectoryPath();
    if (result != null) {
      widget.onPathSelected?.call(result);
    }
  }
}
