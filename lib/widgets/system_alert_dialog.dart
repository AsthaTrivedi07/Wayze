import 'package:flutter/material.dart';

enum AlertType {
  success,
  error,
  warning,
  info,
}

/// Professional system alert dialog for government UI
class SystemAlertDialog
    extends
        StatelessWidget {
  final String title;
  final String message;
  final AlertType type;

  const SystemAlertDialog({
    super.key,
    required this.title,
    required this.message,
    required this.type,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    return Dialog(
      backgroundColor: const Color(
        0xFF1A2332,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(
          8,
        ),
        side: const BorderSide(
          color: Color(
            0xFF37474F,
          ),
          width: 0.5,
        ),
      ),
      child: Container(
        padding: const EdgeInsets.all(
          24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: _getAlertColor().withValues(
                      alpha: 0.2,
                    ),
                    borderRadius: BorderRadius.circular(
                      6,
                    ),
                  ),
                  child: Icon(
                    _getAlertIcon(),
                    color: _getAlertColor(),
                    size: 18,
                  ),
                ),
                const SizedBox(
                  width: 12,
                ),
                Expanded(
                  child: Text(
                    title,
                    style:
                        Theme.of(
                          context,
                        ).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: const Color(
                            0xFFE8EAF6,
                          ),
                        ),
                  ),
                ),
              ],
            ),
            const SizedBox(
              height: 16,
            ),
            Text(
              message,
              style:
                  Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(
                    color: const Color(
                      0xFFB0BEC5,
                    ),
                    height: 1.5,
                  ),
            ),
            const SizedBox(
              height: 24,
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(
                    context,
                  ).pop(),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(
                      0xFF00BCD4,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                  ),
                  child: const Text(
                    'ACKNOWLEDGE',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Color _getAlertColor() {
    switch (type) {
      case AlertType.success:
        return const Color(
          0xFF4CAF50,
        );
      case AlertType.error:
        return const Color(
          0xFFFF5252,
        );
      case AlertType.warning:
        return const Color(
          0xFFFF9800,
        );
      case AlertType.info:
        return const Color(
          0xFF00BCD4,
        );
    }
  }

  IconData _getAlertIcon() {
    switch (type) {
      case AlertType.success:
        return Icons.check_circle_outline;
      case AlertType.error:
        return Icons.error_outline;
      case AlertType.warning:
        return Icons.warning_amber_outlined;
      case AlertType.info:
        return Icons.info_outline;
    }
  }
}
