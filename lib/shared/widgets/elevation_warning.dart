/// Shared Widgets - Elevation Warning Banner
///
/// Banner widget shown when running without administrator privileges.

import 'package:fluent_ui/fluent_ui.dart';

class ElevationWarningBanner extends StatelessWidget {
  final bool isElevated;
  final VoidCallback? onRequestElevation;

  const ElevationWarningBanner({
    super.key,
    required this.isElevated,
    this.onRequestElevation,
  });

  @override
  Widget build(BuildContext context) {
    if (isElevated) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: const Color(0xFFFFF4CE),
      child: Row(
        children: [
          const Icon(
            FluentIcons.warning,
            color: Color(0xFF8A6D00),
            size: 16,
          ),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Running without administrator privileges. Some features may be limited.',
              style: TextStyle(color: Color(0xFF8A6D00)),
            ),
          ),
          if (onRequestElevation != null) ...[
            const SizedBox(width: 8),
            HyperlinkButton(
              onPressed: onRequestElevation,
              child: const Text('Learn more'),
            ),
          ],
        ],
      ),
    );
  }
}

/// Status indicator for elevation state
class ElevationStatusIndicator extends StatelessWidget {
  final bool isElevated;

  const ElevationStatusIndicator({
    super.key,
    required this.isElevated,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isElevated
            ? const Color(0xFF107C10).withOpacity(0.1)
            : const Color(0xFFFF8C00).withOpacity(0.1),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: isElevated
              ? const Color(0xFF107C10).withOpacity(0.3)
              : const Color(0xFFFF8C00).withOpacity(0.3),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isElevated ? FluentIcons.shield : FluentIcons.warning,
            size: 12,
            color: isElevated
                ? const Color(0xFF107C10)
                : const Color(0xFFFF8C00),
          ),
          const SizedBox(width: 4),
          Text(
            isElevated ? 'Admin' : 'Limited',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: isElevated
                  ? const Color(0xFF107C10)
                  : const Color(0xFFFF8C00),
            ),
          ),
        ],
      ),
    );
  }
}
