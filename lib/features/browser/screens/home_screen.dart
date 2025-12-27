/// Home Screen
///
/// Main screen of the WinPermit application with navigation.

import 'package:fluent_ui/fluent_ui.dart';

import '../../../core/ffi/native_library.dart';
import '../../../shared/widgets/window_title_bar.dart';
import '../widgets/file_browser_panel.dart';
import '../../editor/screens/permission_editor_screen.dart';
import '../../snapshots/screens/snapshot_manager_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;
  String? _selectedPath;
  bool _isInitialized = false;
  bool _isElevated = false;
  String? _initError;

  @override
  void initState() {
    super.initState();
    _initializeNativeLibrary();
  }

  Future<void> _initializeNativeLibrary() async {
    try {
      await NativeLibrary.instance.initialize();
      setState(() {
        _isInitialized = true;
        _isElevated = NativeLibrary.instance.isElevated;
      });
    } catch (e) {
      setState(() {
        _initError = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        WindowTitleBar(
          title: 'WinPermit',
          isElevated: _isElevated,
        ),
        Expanded(
          child: _buildContent(),
        ),
      ],
    );
  }

  Widget _buildContent() {
    if (_initError != null) {
      return _buildErrorView();
    }

    if (!_isInitialized) {
      return _buildLoadingView();
    }

    return NavigationView(
      pane: NavigationPane(
        selected: _selectedIndex,
        onChanged: (index) => setState(() => _selectedIndex = index),
        displayMode: PaneDisplayMode.compact,
        items: [
          PaneItem(
            icon: const Icon(FluentIcons.folder_open),
            title: const Text('Browse'),
            body: FileBrowserPanel(
              selectedPath: _selectedPath,
              onPathSelected: (path) {
                setState(() => _selectedPath = path);
              },
              onEditPermissions: (path) {
                setState(() {
                  _selectedPath = path;
                  _selectedIndex = 1;
                });
              },
            ),
          ),
          PaneItem(
            icon: const Icon(FluentIcons.permissions),
            title: const Text('Permissions'),
            body: PermissionEditorScreen(
              path: _selectedPath,
              isElevated: _isElevated,
            ),
          ),
          PaneItem(
            icon: const Icon(FluentIcons.history),
            title: const Text('Snapshots'),
            body: const SnapshotManagerScreen(),
          ),
        ],
        footerItems: [
          PaneItemSeparator(),
          PaneItem(
            icon: Icon(
              FluentIcons.shield,
              color: _isElevated ? const Color(0xFF28A745) : null,
            ),
            title: Text(_isElevated ? 'Admin' : 'User'),
            body: const SizedBox.shrink(),
            onTap: () {
              if (!_isElevated) _showElevationDialog();
            },
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingView() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ProgressRing(),
          const SizedBox(height: 20),
          Text(
            'Loading...',
            style: FluentTheme.of(context).typography.body,
          ),
        ],
      ),
    );
  }

  Widget _buildErrorView() {
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 400),
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              FluentIcons.error_badge,
              size: 56,
              color: Color(0xFFDC3545),
            ),
            const SizedBox(height: 20),
            Text(
              'Initialization Failed',
              style: FluentTheme.of(context).typography.subtitle,
            ),
            const SizedBox(height: 12),
            Text(
              _initError!,
              textAlign: TextAlign.center,
              style: FluentTheme.of(context).typography.body?.copyWith(
                color: FluentTheme.of(context).inactiveColor,
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () {
                setState(() => _initError = null);
                _initializeNativeLibrary();
              },
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Text('Retry'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showElevationDialog() {
    showDialog(
      context: context,
      builder: (context) => ContentDialog(
        title: const Text('Admin Required'),
        content: const Text(
          'Some features require administrator privileges.\n\n'
          'Right-click the app and select "Run as administrator".',
        ),
        actions: [
          FilledButton(
            child: const Text('OK'),
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }
}
