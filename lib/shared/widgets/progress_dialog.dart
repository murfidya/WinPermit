/// Shared Widgets - Progress Dialog
///
/// Dialog for showing progress of long-running operations.

import 'package:fluent_ui/fluent_ui.dart';

class ProgressDialog extends StatelessWidget {
  final String title;
  final String message;
  final double? progress;
  final String? currentItem;
  final bool canCancel;
  final VoidCallback? onCancel;

  const ProgressDialog({
    super.key,
    required this.title,
    required this.message,
    this.progress,
    this.currentItem,
    this.canCancel = false,
    this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    return ContentDialog(
      title: Text(title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(message),
          const SizedBox(height: 16),
          if (progress != null)
            ProgressBar(value: progress! * 100)
          else
            const ProgressBar(),
          if (currentItem != null) ...[
            const SizedBox(height: 8),
            Text(
              currentItem!,
              style: FluentTheme.of(context).typography.caption,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          if (progress != null) ...[
            const SizedBox(height: 8),
            Text(
              '${(progress! * 100).toStringAsFixed(0)}%',
              style: FluentTheme.of(context).typography.caption,
            ),
          ],
        ],
      ),
      actions: canCancel
          ? [
              Button(
                child: const Text('Cancel'),
                onPressed: onCancel,
              ),
            ]
          : null,
    );
  }

  /// Show progress dialog
  static Future<T?> show<T>({
    required BuildContext context,
    required String title,
    required String message,
    required Future<T> Function(void Function(double, String?) updateProgress)
        operation,
    bool canCancel = false,
  }) async {
    double currentProgress = 0;
    String? currentItem;
    bool cancelled = false;

    return showDialog<T>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            // Start the operation
            operation((progress, item) {
              if (!cancelled) {
                setState(() {
                  currentProgress = progress;
                  currentItem = item;
                });
              }
            }).then((result) {
              if (!cancelled && context.mounted) {
                Navigator.of(context).pop(result);
              }
            }).catchError((error) {
              if (!cancelled && context.mounted) {
                Navigator.of(context).pop();
              }
            });

            return ProgressDialog(
              title: title,
              message: message,
              progress: currentProgress,
              currentItem: currentItem,
              canCancel: canCancel,
              onCancel: () {
                cancelled = true;
                Navigator.of(context).pop();
              },
            );
          },
        );
      },
    );
  }
}
