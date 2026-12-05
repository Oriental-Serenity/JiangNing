import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import '../navigator_key.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// 通知动作按钮
class NotificationAction {
  final String label;
  final VoidCallback onTap;
  final bool isPrimary;

  const NotificationAction({
    required this.label,
    required this.onTap,
    this.isPrimary = false,
  });
}

/// 通知服务 - 当前实现为应用内通知（唤起窗口 + 居中 Dialog）
/// 后续可替换为 flutter_local_notifications 实现系统级通知
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  /// 显示通知
  Future<void> show({
    required String title,
    required String body,
    IconData? icon,
    Color? iconColor,
    List<NotificationAction>? actions,
  }) async {
    // 唤起窗口并聚焦
    try {
      await windowManager.show();
      await windowManager.focus();
    } catch (_) {}

    final ctx = appNavigatorKey.currentContext;
    if (ctx == null) return;

    showDialog(
      context: ctx,
      barrierDismissible: actions == null || actions.isEmpty,
      builder: (dialogCtx) => _NotificationDialog(
        title: title,
        body: body,
        icon: icon,
        iconColor: iconColor,
        actions: actions,
        onDismiss: () => Navigator.of(dialogCtx).pop(),
      ),
    );
  }
}

class _NotificationDialog extends StatelessWidget {
  final String title;
  final String body;
  final IconData? icon;
  final Color? iconColor;
  final List<NotificationAction>? actions;
  final VoidCallback onDismiss;

  const _NotificationDialog({
    required this.title,
    required this.body,
    this.icon,
    this.iconColor,
    this.actions,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: Container(
        width: 340,
        padding: const EdgeInsets.fromLTRB(24, 22, 24, 18),
        decoration: BoxDecoration(
          color: AppColors.cardBg,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.15),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: (iconColor ?? AppTheme.accentBlue).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(icon, size: 26, color: iconColor ?? AppTheme.accentBlue),
              ),
              const SizedBox(height: 14),
            ],
            Text(
              title,
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              body,
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.5),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            if (actions != null && actions!.isNotEmpty)
              Row(
                children: [
                  Expanded(
                    child: _buildActionButton(
                      actions!.first,
                      isFull: actions!.length == 1,
                    ),
                  ),
                  if (actions!.length > 1) ...[
                    const SizedBox(width: 10),
                    Expanded(child: _buildActionButton(actions![1])),
                  ],
                ],
              )
            else
              GestureDetector(
                onTap: onDismiss,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  decoration: BoxDecoration(
                    color: AppTheme.accentBlue,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '知道了',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.white),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButton(NotificationAction action, {bool isFull = false}) {
    return GestureDetector(
      onTap: () {
        onDismiss();
        action.onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: action.isPrimary ? AppTheme.accentBlue : AppColors.inputBg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          action.label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: action.isPrimary ? Colors.white : AppColors.textPrimary,
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
