/// Shared Widgets - File Browser Tree
///
/// Tree view widget for browsing the file system.

import 'dart:io';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:path/path.dart' as p;

import '../../core/models/file_permission.dart';

/// File system tree node
class FileTreeNode {
  final String path;
  final String name;
  final bool isDirectory;
  final bool isExpanded;
  final bool isLoading;
  final List<FileTreeNode> children;
  final bool hasChildren;

  const FileTreeNode({
    required this.path,
    required this.name,
    required this.isDirectory,
    this.isExpanded = false,
    this.isLoading = false,
    this.children = const [],
    this.hasChildren = true,
  });

  FileTreeNode copyWith({
    String? path,
    String? name,
    bool? isDirectory,
    bool? isExpanded,
    bool? isLoading,
    List<FileTreeNode>? children,
    bool? hasChildren,
  }) {
    return FileTreeNode(
      path: path ?? this.path,
      name: name ?? this.name,
      isDirectory: isDirectory ?? this.isDirectory,
      isExpanded: isExpanded ?? this.isExpanded,
      isLoading: isLoading ?? this.isLoading,
      children: children ?? this.children,
      hasChildren: hasChildren ?? this.hasChildren,
    );
  }
}

/// File browser tree widget
class FileBrowserTree extends StatefulWidget {
  final Function(String path)? onPathSelected;
  final String? selectedPath;
  final bool showFiles;

  const FileBrowserTree({
    super.key,
    this.onPathSelected,
    this.selectedPath,
    this.showFiles = true,
  });

  @override
  State<FileBrowserTree> createState() => _FileBrowserTreeState();
}

class _FileBrowserTreeState extends State<FileBrowserTree> {
  List<FileTreeNode> _roots = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadDrives();
  }

  Future<void> _loadDrives() async {
    setState(() => _isLoading = true);

    try {
      // Get available drives on Windows
      final drives = <FileTreeNode>[];

      // Check common drive letters
      for (var letter in 'CDEFGHIJKLMNOPQRSTUVWXYZ'.split('')) {
        final drivePath = '$letter:\\';
        final drive = Directory(drivePath);

        try {
          if (await drive.exists()) {
            drives.add(FileTreeNode(
              path: drivePath,
              name: '$letter:',
              isDirectory: true,
            ));
          }
        } catch (_) {
          // Drive not accessible
        }
      }

      setState(() {
        _roots = drives;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  Future<List<FileTreeNode>> _loadChildren(String path) async {
    final dir = Directory(path);
    final children = <FileTreeNode>[];

    try {
      await for (final entity in dir.list()) {
        final isDir = entity is Directory;

        if (!widget.showFiles && !isDir) continue;

        // Skip hidden/system files
        final name = p.basename(entity.path);
        if (name.startsWith('.') || name.startsWith('\$')) continue;

        children.add(FileTreeNode(
          path: entity.path,
          name: name,
          isDirectory: isDir,
          hasChildren: isDir,
        ));
      }

      // Sort: directories first, then alphabetically
      children.sort((a, b) {
        if (a.isDirectory != b.isDirectory) {
          return a.isDirectory ? -1 : 1;
        }
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    } catch (e) {
      // Access denied or other error
    }

    return children;
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: ProgressRing());
    }

    if (_roots.isEmpty) {
      return const Center(
        child: Text('No drives available'),
      );
    }

    return ListView.builder(
      itemCount: _roots.length,
      itemBuilder: (context, index) {
        return _buildTreeNode(_roots[index], 0, (node) {
          final rootIndex = _roots.indexWhere((r) => r.path == node.path);
          if (rootIndex != -1) {
            setState(() => _roots[rootIndex] = node);
          }
        });
      },
    );
  }

  Widget _buildTreeNode(
    FileTreeNode node,
    int depth,
    Function(FileTreeNode) onUpdate,
  ) {
    final theme = FluentTheme.of(context);
    final isSelected = widget.selectedPath == node.path;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HoverButton(
          onPressed: () {
            widget.onPathSelected?.call(node.path);
          },
          builder: (context, states) {
            return Container(
              color: isSelected
                  ? theme.accentColor.withOpacity(0.2)
                  : states.isHovering
                      ? theme.cardColor
                      : null,
              child: Padding(
                padding: EdgeInsets.only(left: depth * 20.0),
                child: Row(
                  children: [
                    // Expand/collapse button
                    if (node.isDirectory && node.hasChildren)
                      IconButton(
                        icon: node.isLoading
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: ProgressRing(strokeWidth: 2),
                              )
                            : Icon(
                                node.isExpanded
                                    ? FluentIcons.chevron_down
                                    : FluentIcons.chevron_right,
                                size: 12,
                              ),
                        onPressed: () => _toggleExpand(node, onUpdate),
                      )
                    else
                      const SizedBox(width: 32),

                    // Icon
                    Icon(
                      node.isDirectory
                          ? (node.isExpanded
                              ? FluentIcons.folder_open
                              : FluentIcons.folder)
                          : _getFileIcon(node.name),
                      size: 16,
                      color: node.isDirectory
                          ? const Color(0xFFE8A838)
                          : null,
                    ),
                    const SizedBox(width: 8),

                    // Name
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Text(
                          node.name,
                          style: theme.typography.body,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),

        // Children
        if (node.isExpanded)
          ...node.children.map((child) {
            return _buildTreeNode(child, depth + 1, (updatedChild) {
              final childIndex = node.children.indexWhere(
                (c) => c.path == updatedChild.path,
              );
              if (childIndex != -1) {
                final newChildren = List<FileTreeNode>.from(node.children);
                newChildren[childIndex] = updatedChild;
                onUpdate(node.copyWith(children: newChildren));
              }
            });
          }),
      ],
    );
  }

  Future<void> _toggleExpand(
    FileTreeNode node,
    Function(FileTreeNode) onUpdate,
  ) async {
    if (!node.isDirectory) return;

    if (node.isExpanded) {
      // Collapse
      onUpdate(node.copyWith(isExpanded: false));
    } else {
      // Expand and load children
      onUpdate(node.copyWith(isLoading: true));

      final children = await _loadChildren(node.path);

      onUpdate(node.copyWith(
        isExpanded: true,
        isLoading: false,
        children: children,
        hasChildren: children.isNotEmpty,
      ));
    }
  }

  IconData _getFileIcon(String fileName) {
    final ext = p.extension(fileName).toLowerCase();

    switch (ext) {
      case '.exe':
      case '.msi':
        return FluentIcons.app_icon_default;
      case '.txt':
      case '.log':
        return FluentIcons.text_document;
      case '.doc':
      case '.docx':
        return FluentIcons.document;
      case '.xls':
      case '.xlsx':
        return FluentIcons.table;
      case '.pdf':
        return FluentIcons.page;
      case '.zip':
      case '.rar':
      case '.7z':
        return FluentIcons.archive;
      case '.jpg':
      case '.jpeg':
      case '.png':
      case '.gif':
      case '.bmp':
        return FluentIcons.photo2;
      case '.mp3':
      case '.wav':
      case '.flac':
        return FluentIcons.music_in_collection;
      case '.mp4':
      case '.avi':
      case '.mkv':
        return FluentIcons.video;
      default:
        return FluentIcons.page;
    }
  }
}
