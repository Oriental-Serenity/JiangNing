import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../widgets/task_section.dart';
import '../widgets/exercise_section.dart';
import '../widgets/note_section.dart';
import '../widgets/dashboard_settings_section.dart';
import '../widgets/app_usage_section.dart';
import '../services/dashboard_settings_service.dart';

/// 效率仪表盘页面（独立窗口展示）
class EfficiencyDashboardPage extends StatefulWidget {
  const EfficiencyDashboardPage({super.key, this.initialTab});
  final String? initialTab;

  @override
  State<EfficiencyDashboardPage> createState() =>
      _EfficiencyDashboardPageState();
}

class _EfficiencyDashboardPageState extends State<EfficiencyDashboardPage> {
  int _selectedNav = 0;

  @override
  void initState() {
    super.initState();
    if (widget.initialTab != null) {
      final tabs = DashboardSettingsService.instance.visibleTabs;
      final idx = tabs.indexWhere((t) => t.id == widget.initialTab);
      if (idx >= 0) _selectedNav = idx;
    }
  }

  int _lastSettingsIndex = -1;

  /// 构建导航列表：可见动态Tab + [设置]
  List<_NavItem> get _navItems {
    final items = <_NavItem>[];
    for (final tab in DashboardSettingsService.instance.visibleTabs) {
      items.add(_NavItem(icon: tab.icon, label: tab.label, color: tab.color));
    }
    items.add(
      _NavItem(
        icon: Icons.settings,
        label: '设置',
        color: const Color(0xFF6C8EFF),
      ),
    );
    return items;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      autofocus: true,
      onKeyEvent: (node, event) {
        // ESC 层级关闭：先关弹窗，再关效率中心窗口，回到主界面
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.escape) {
          _closeWindow();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: ListenableBuilder(
        listenable: DashboardSettingsService.instance,
        builder: (context, _) {
          // 提前同步设置页索引：开启/关闭 tab 后左侧导航和内容区都保持选中设置页
          final items = _navItems;
          final settingsIndex = items.length - 1;
          if (_lastSettingsIndex != -1 && _selectedNav == _lastSettingsIndex) {
            _selectedNav = settingsIndex;
          }
          _lastSettingsIndex = settingsIndex;

          return Scaffold(
            backgroundColor: AppColors.pageBg,
            body: SafeArea(
              child: Row(
                children: [
                  _buildSideNav(),
                  Expanded(child: _buildContent()),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// ESC 关闭：优先关闭弹窗，弹窗不存在时关闭效率中心回到主界面
  void _closeWindow() {
    Navigator.of(context).pop();
  }

  // ==================== 左侧导航 ====================

  Widget _buildSideNav() {
    return Container(
      width: 200,
      margin: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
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
        children: [
          const SizedBox(height: 16),
          _buildLogo(),
          const SizedBox(height: 20),
          ..._navItems.asMap().entries.map((e) {
            final selected = _selectedNav == e.key;
            final color = e.value.color;
            return GestureDetector(
              onTap: () => setState(() => _selectedNav = e.key),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: selected ? color.withValues(alpha: 0.1) : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Icon(
                      e.value.icon,
                      size: 18,
                      color: selected ? color : AppColors.textSecondary,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      e.value.label,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: selected ? color : AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
          const Spacer(),
          // 关闭按钮
          GestureDetector(
            onTap: () => Navigator.of(context).pop(),
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(Icons.close, size: 18, color: Colors.red),
                  const SizedBox(width: 10),
                  Text(
                    '关闭窗口',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Colors.red.shade700,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Text(
                  '专注每一刻',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.textHint,
                    fontStyle: FontStyle.italic,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '让时间创造更多可能',
                  style: TextStyle(fontSize: 10, color: AppColors.textHint),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLogo() {
    return Row(
      children: [
        const SizedBox(width: 16),
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.asset(
            'assets/app_icon.png',
            width: 36,
            height: 36,
            fit: BoxFit.cover,
          ),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'ApexFast',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            Text(
              '效率中心',
              style: TextStyle(fontSize: 10, color: AppColors.textSecondary),
            ),
          ],
        ),
      ],
    );
  }

  // ==================== 主内容区 ====================

  Widget _buildContent() {
    final items = _navItems;
    final settingsIndex = items.length - 1;

    // 设置页（最后一项）：切换开关后保持停留在设置页，不跳转到其他导航
    if (_selectedNav >= settingsIndex) {
      _selectedNav = settingsIndex;
      return const Padding(
        padding: EdgeInsets.all(12),
        child: DashboardSettingsSection(),
      );
    }

    // 动态 Tab（根据 id 匹配）
    final visibleTabs = DashboardSettingsService.instance.visibleTabs;
    if (_selectedNav < 0 || _selectedNav >= visibleTabs.length) {
      _selectedNav = 0;
    }
    final tabId = visibleTabs[_selectedNav].id;
    switch (tabId) {
      case 'task':
        return const Padding(padding: EdgeInsets.all(12), child: TaskSection());
      case 'exercise':
        return const Padding(
          padding: EdgeInsets.all(12),
          child: ExerciseSection(),
        );
      case 'note':
        return const Padding(padding: EdgeInsets.all(12), child: NoteSection());
      case 'usage':
        return const Padding(
          padding: EdgeInsets.all(12),
          child: AppUsageSection(),
        );
      default:
        return const SizedBox.shrink();
    }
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
