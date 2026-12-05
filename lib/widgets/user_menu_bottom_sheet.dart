import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/app_colors.dart';
import '../services/auth_service.dart';

/// 用户菜单底部弹窗
class UserMenuBottomSheet extends StatelessWidget {
  final VoidCallback onOpenSettings;

  const UserMenuBottomSheet({super.key, required this.onOpenSettings});

  @override
  Widget build(BuildContext context) {
    final user = AuthService.instance.currentUser;
    final email = user?.email ?? '';
    return Material(
      color: AppColors.cardBg,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 16),
            ListTile(
              leading: CircleAvatar(
                backgroundColor: AppTheme.accentBlue,
                child: Text(
                  email.isNotEmpty ? email[0].toUpperCase() : 'U',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                ),
              ),
              title: Text(email.isNotEmpty ? email.split('@')[0] : '用户',
                  style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
              subtitle: Text(email, style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            ),
            Divider(color: AppColors.divider),
            ListTile(
              leading: Icon(Icons.settings_outlined, color: AppColors.textSecondary),
              title: Text('账号设置', style: TextStyle(color: AppColors.textPrimary)),
              onTap: () {
                Navigator.of(context).pop();
                onOpenSettings();
              },
            ),
            ListTile(
              leading: const Icon(Icons.logout, color: Colors.red),
              title: const Text('退出登录', style: TextStyle(color: Colors.red)),
              onTap: () async {
                Navigator.of(context).pop();
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (dialogCtx) => AlertDialog(
                    backgroundColor: AppColors.cardBg,
                    title: Text('退出登录',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                    content: Text('确定要退出当前账号吗？',
                        style: TextStyle(color: AppColors.textSecondary, fontSize: 14)),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(dialogCtx).pop(false),
                        child: Text('取消', style: TextStyle(color: AppColors.textSecondary)),
                      ),
                      TextButton(
                        onPressed: () => Navigator.of(dialogCtx).pop(true),
                        child: Text('退出', style: TextStyle(color: Colors.red, fontWeight: FontWeight.w600)),
                      ),
                    ],
                  ),
                );
                if (confirm == true) {
                  await AuthService.instance.signOut();
                }
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  /// 显示用户菜单
  static Future<void> show(BuildContext context, {required VoidCallback onOpenSettings}) {
    return showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => UserMenuBottomSheet(onOpenSettings: onOpenSettings),
    );
  }
}
