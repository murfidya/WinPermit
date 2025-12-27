/// Shared Widgets - ACE Card
///
/// Card widget for displaying an Access Control Entry.

import 'package:fluent_ui/fluent_ui.dart';

import '../../core/models/access_control_entry.dart';
import '../theme/app_theme.dart';

/// Card widget displaying an Access Control Entry
class AceCard extends StatelessWidget {
  final AccessControlEntry entry;
  final VoidCallback? onEdit;
  final VoidCallback? onRemove;
  final bool isSelected;

  const AceCard({
    super.key,
    required this.entry,
    this.onEdit,
    this.onRemove,
    this.isSelected = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = FluentTheme.of(context);
    final isAllow = entry.isAllow;

    return Card(
      backgroundColor: isSelected
          ? theme.accentColor.withOpacity(0.1)
          : null,
      borderColor: isSelected
          ? theme.accentColor
          : Colors.transparent,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            // Permission type indicator
            Container(
              width: 4,
              height: 50,
              decoration: BoxDecoration(
                color: isAllow ? AppTheme.allowColor : AppTheme.denyColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 12),

            // User/Group icon
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: theme.accentColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Icon(
                entry.domainName.isNotEmpty
                    ? FluentIcons.group
                    : FluentIcons.contact,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),

            // Principal info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        entry.displayName,
                        style: theme.typography.bodyStrong,
                      ),
                      if (entry.isInherited) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.inheritedColor.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'Inherited',
                            style: theme.typography.caption?.copyWith(
                              color: AppTheme.inheritedColor,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    entry.sid,
                    style: theme.typography.caption?.copyWith(
                      color: theme.typography.caption?.color?.withOpacity(0.7),
                    ),
                  ),
                ],
              ),
            ),

            // Permission level
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: (isAllow ? AppTheme.allowColor : AppTheme.denyColor)
                        .withOpacity(0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    '${entry.aceType.displayName}: ${entry.accessLevel.displayName}',
                    style: theme.typography.caption?.copyWith(
                      color: isAllow ? AppTheme.allowColor : AppTheme.denyColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  entry.aceFlags.description,
                  style: theme.typography.caption?.copyWith(
                    color: theme.typography.caption?.color?.withOpacity(0.6),
                  ),
                ),
              ],
            ),

            // Action buttons
            if (onEdit != null || onRemove != null) ...[
              const SizedBox(width: 12),
              Column(
                children: [
                  if (onEdit != null && !entry.isInherited)
                    IconButton(
                      icon: const Icon(FluentIcons.edit, size: 16),
                      onPressed: onEdit,
                    ),
                  if (onRemove != null && !entry.isInherited)
                    IconButton(
                      icon: const Icon(FluentIcons.delete, size: 16),
                      onPressed: onRemove,
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Compact version of ACE card for lists
class AceListTile extends StatelessWidget {
  final AccessControlEntry entry;
  final VoidCallback? onTap;
  final bool isSelected;

  const AceListTile({
    super.key,
    required this.entry,
    this.onTap,
    this.isSelected = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = FluentTheme.of(context);
    final isAllow = entry.isAllow;

    return ListTile.selectable(
      selected: isSelected,
      onPressed: onTap,
      leading: Container(
        width: 4,
        height: 32,
        decoration: BoxDecoration(
          color: isAllow ? AppTheme.allowColor : AppTheme.denyColor,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
      title: Row(
        children: [
          Text(entry.displayName),
          if (entry.isInherited) ...[
            const SizedBox(width: 8),
            Icon(
              FluentIcons.link,
              size: 12,
              color: AppTheme.inheritedColor,
            ),
          ],
        ],
      ),
      subtitle: Text(entry.accessLevel.displayName),
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: (isAllow ? AppTheme.allowColor : AppTheme.denyColor)
              .withOpacity(0.1),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          entry.aceType.displayName,
          style: theme.typography.caption?.copyWith(
            color: isAllow ? AppTheme.allowColor : AppTheme.denyColor,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
