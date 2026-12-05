import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../pages/efficiency_dashboard_page.dart';
import '../navigator_key.dart';
import '../services/dashboard_settings_service.dart';
import '../services/theme_service.dart';
import 'task_section.dart';
import 'exercise_section.dart';
import 'note_section.dart';
import 'app_usage_section.dart';

/// 效率中心 - 顶部 Tab 切换（Tab 列表和排序由 DashboardSettingsService 控制）
class EfficiencyCenter extends StatefulWidget {
  const EfficiencyCenter({super.key});

  @override
  State<EfficiencyCenter> createState() => _EfficiencyCenterState();
}

class _EfficiencyCenterState extends State<EfficiencyCenter> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        DashboardSettingsService.instance,
        ThemeService.instance,
      ]),
      builder: (context, _) {
        final tabs = DashboardSettingsService.instance.visibleTabs;
        // 边界检查：tab 数量变化时防止越界
        if (_currentIndex >= tabs.length) _currentIndex = 0;

        return Container(
          decoration: BoxDecoration(
            color: AppColors.cardBg,
            borderRadius: BorderRadius.circular(AppTheme.radiusLg),
            boxShadow: AppTheme.cardShadow,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppTheme.radiusLg),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildTabBar(tabs),
                  const SizedBox(height: 12),
                  Expanded(child: _buildContent(tabs)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTabBar(List<DashboardTabConfig> tabs) {
    return Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: tabs.asMap().entries.map((e) {
                final index = e.key;
                final tab = e.value;
                final active = _currentIndex == index;
                return GestureDetector(
                  onTap: () => setState(() => _currentIndex = index),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    margin: const EdgeInsets.only(right: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: active
                          ? tab.color.withValues(alpha: 0.1)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          tab.icon,
                          size: 16,
                          color: active ? tab.color : AppColors.textSecondary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          tab.label,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: active
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: active ? tab.color : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        GestureDetector(
          onTap: _openDashboardWindow,
          child: Tooltip(
            message: '展开为独立窗口',
            child: Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.inputBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                Icons.open_in_new,
                size: 16,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _openDashboardWindow() async {
    final context = appNavigatorKey.currentContext;
    if (context == null) return;
    // 把当前选中的 tab 透传给独立窗口，打开后默认停留在同一 tab
    final tabs = DashboardSettingsService.instance.visibleTabs;
    final initialTab = (_currentIndex >= 0 && _currentIndex < tabs.length)
        ? tabs[_currentIndex].id
        : null;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => EfficiencyDashboardPage(initialTab: initialTab),
      ),
    );
  }

  Widget _buildContent(List<DashboardTabConfig> tabs) {
    if (tabs.isEmpty) {
      return Center(
        child: Text(
          '暂无 Tab，请在设置中开启',
          style: TextStyle(fontSize: 13, color: AppColors.textHint),
        ),
      );
    }
    if (_currentIndex >= tabs.length) _currentIndex = 0;
    final tabId = tabs[_currentIndex].id;
    switch (tabId) {
      case 'task':
        return const TaskSection();
      case 'exercise':
        return const ExerciseSection();
      case 'note':
        return const NoteSection();
      case 'usage':
        return const AppUsageSection();
      default:
        return const SizedBox.shrink();
    }
  }
}
