import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import '../theme/app_colors.dart';
import '../services/auth_service.dart';
import '../services/theme_service.dart';
import '../services/app_settings_service.dart';
import '../services/tray_service.dart';
import '../services/search_settings_service.dart';
import '../services/cloud_sync_service.dart';
import 'login_page.dart';
import 'settings/settings_common.dart';
import 'settings/general_section.dart';
import 'settings/search_settings_section.dart';
import 'settings/misc_sections.dart';

/// 设置页面 - 左侧导航 + 右侧卡片式设置项
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  int _selectedNav = 0;
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
  }

  final List<_NavItem> _navItems = [
    _NavItem(
      icon: Icons.person_outline,
      label: '账号信息',
      color: Color(0xFF4A6CF7),
    ),
    _NavItem(
      icon: Icons.settings_outlined,
      label: '通用设置',
      color: Color(0xFFFF8A3D),
    ),
    _NavItem(
      icon: Icons.keyboard_outlined,
      label: '快捷键',
      color: Color(0xFF00C2A8),
    ),
    _NavItem(icon: Icons.search, label: '搜索设置', color: Color(0xFF7C5CFC)),
    _NavItem(
      icon: Icons.security_outlined,
      label: '数据管理',
      color: Color(0xFF22C55E),
    ),
    _NavItem(icon: Icons.info_outline, label: '关于我们', color: Color(0xFF64748B)),
  ];

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): _closeWindow,
      },
      child: Focus(
        autofocus: true,
        child: ListenableBuilder(
          listenable: Listenable.merge([
            ThemeService.instance,
            AppSettingsService.instance,
            SearchSettingsService.instance,
          ]),
          builder: (context, _) {
            return Scaffold(
              backgroundColor: AppColors.pageBg,
              body: Column(
                children: [
                  _buildTopBar(),
                  Expanded(
                    child: Row(
                      children: [
                        _buildSideNav(),
                        Expanded(
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              return SingleChildScrollView(
                                padding: const EdgeInsets.all(24),
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(
                                    minHeight: constraints.maxHeight - 48,
                                  ),
                                  child: Align(
                                    alignment: Alignment.topCenter,
                                    child: _buildContent(),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  // ==================== 顶部栏 ====================

  Widget _buildTopBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 24, 16),
      child: Row(
        children: [
          GestureDetector(
            onTap: _closeWindow,
            child: Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.cardBg,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Icon(
                Icons.arrow_back,
                size: 20,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(width: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.asset(
              'assets/app_icon.png',
              width: 40,
              height: 40,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '软件设置',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              Text(
                '偏好、运行环境与本机数据',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
            ],
          ),
          const Spacer(),
          GestureDetector(
            onTap: _resetDefaults,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.cardBg,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.refresh, size: 16, color: AppColors.textSecondary),
                  const SizedBox(width: 6),
                  Text(
                    '恢复默认',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _resetDefaults() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('恢复默认设置'),
        content: const Text('将恢复快捷键、剪贴板、搜索和开机自启等设置。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('恢复'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await AppSettingsService.instance.resetDefaults();
    if (!mounted) return;
    await TrayService.instance.setEnabled(true);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('已恢复默认设置'),
        duration: Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // ==================== 左侧导航 ====================

  Widget _buildSideNav() {
    return Container(
      width: 220,
      margin: const EdgeInsets.only(left: 16, bottom: 16),
      decoration: BoxDecoration(
        color: AppColors.navBg,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 12),
          ..._navItems.asMap().entries.map((e) {
            final selected = _selectedNav == e.key;
            final color = e.value.color;
            return _NavItemTile(
              icon: e.value.icon,
              label: e.value.label,
              color: color,
              selected: selected,
              onTap: () => setState(() => _selectedNav = e.key),
            );
          }),
        ],
      ),
    );
  }

  // ==================== 右侧内容 ====================

  Widget _buildContent() {
    switch (_selectedNav) {
      case 0:
        return _buildAccountSection();
      case 1:
        return ListenableBuilder(
          listenable: AppSettingsService.instance,
          builder: (context, _) => GeneralSettingsSection(
            showTray: AppSettingsService.instance.showTray,
            onShowTrayChanged: (v) async {
              await AppSettingsService.instance.setShowTray(v);
              await TrayService.instance.setEnabled(v);
            },
          ),
        );
      case 2:
        return const ShortcutSettingsSection();
      case 3:
        return const SearchSettingsSection();
      case 4:
        return const PrivacySettingsSection();
      case 5:
        return const AboutSettingsSection();
      default:
        return const SizedBox.shrink();
    }
  }

  // ---------- 账号信息 ----------

  Widget _buildAccountSection() {
    final isLoggedIn = AuthService.instance.isLoggedIn;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SettingsCard(
          title: '账号信息',
          subtitle: isLoggedIn ? '已登录' : '登录后可使用账号功能',
          icon: Icons.person_outline,
          color: const Color(0xFF4A6CF7),
          child: isLoggedIn
              ? _buildLoggedInContent()
              : _buildLoggedOutContent(),
        ),
      ],
    );
  }

  Widget _buildLoggedOutContent() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFF0F4FF), Color(0xFFE0EAFF)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Icon(
              Icons.cloud_sync_outlined,
              size: 38,
              color: AppTheme.accentBlue,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            '未登录',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '登录后可在多设备间同步任务和设置',
            style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: 180,
            height: 46,
            child: ElevatedButton(
              onPressed: _showAuthDialog,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF4A6CF7),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                elevation: 0,
              ),
              child: const Text(
                '登录 / 注册',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoggedInContent() {
    final user = AuthService.instance.currentUser;
    final email = user?.email ?? '';
    return Column(
      children: [
        _buildProfileRow(email),
        const SizedBox(height: 8),
        SettingsActionRow(
          icon: Icons.email_outlined,
          label: '邮箱',
          trailing: Text(
            email,
            style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
          ),
        ),
        SettingsActionRow(
          icon: Icons.sync_rounded,
          label: '云同步',
          trailing: FilledButton.icon(
            onPressed: _syncing ? null : _syncNow,
            icon: _syncing
                ? const SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.sync_rounded, size: 17),
            label: Text(_syncing ? '同步中' : '立即同步'),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF4A6CF7),
              foregroundColor: Colors.white,
              disabledBackgroundColor: const Color(0xFF9DAEE8),
              disabledForegroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
        SettingsActionRow(
          icon: Icons.logout,
          label: '退出登录',
          trailing: const SizedBox.shrink(),
          onTap: _signOut,
          isDestructive: true,
        ),
      ],
    );
  }

  Future<void> _syncNow() async {
    if (_syncing) return;
    setState(() => _syncing = true);
    try {
      await CloudSyncService.instance.syncNow();
      if (!mounted) return;
      final error = CloudSyncService.instance.lastError;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error == null ? CloudSyncService.instance.lastSyncSummary : '同步失败，请检查网络')),
      );
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _showAuthDialog() async {
    final result = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => const LoginPage()));
    if (result == true && mounted) {
      setState(() {});
    }
  }

  Future<void> _signOut() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: AppColors.cardBg,
        title: Text(
          '退出登录',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        content: Text(
          '确定要退出当前账号吗？',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: Text('取消', style: TextStyle(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: Text(
              '退出',
              style: TextStyle(color: Colors.red, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await AuthService.instance.signOut();
      if (mounted) setState(() {});
    }
  }

  void _closeWindow() {
    Navigator.of(context).pop();
  }

  Widget _buildProfileRow(String email) {
    final username = email.isNotEmpty ? email.split('@')[0] : '用户';
    final avatarChar = username.isNotEmpty ? username[0].toUpperCase() : 'U';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF6B8AFF), Color(0xFF9B6BFF)],
              ),
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF6B8AFF).withValues(alpha: 0.3),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Center(
              child: Text(
                avatarChar,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  username,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  email,
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NavItem {
  final IconData icon;
  final String label;
  final Color color;
  const _NavItem({
    required this.icon,
    required this.label,
    required this.color,
  });
}

class _NavItemTile extends StatefulWidget {
  final IconData icon;
  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _NavItemTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_NavItemTile> createState() => _NavItemTileState();
}

class _NavItemTileState extends State<_NavItemTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final bg = widget.selected
        ? widget.color.withValues(alpha: 0.12)
        : (_hovered
              ? Colors.black.withValues(alpha: 0.04)
              : Colors.transparent);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(
                widget.icon,
                size: 20,
                color: widget.selected
                    ? widget.color
                    : (_hovered
                          ? AppColors.textPrimary
                          : AppColors.textSecondary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  widget.label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: widget.selected
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: widget.selected
                        ? widget.color
                        : AppColors.textPrimary,
                  ),
                ),
              ),
              if (widget.selected)
                Icon(Icons.chevron_right, size: 18, color: widget.color),
            ],
          ),
        ),
      ),
    );
  }
}
