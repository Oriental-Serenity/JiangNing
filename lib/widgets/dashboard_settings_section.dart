import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../services/dashboard_settings_service.dart';

/// 效率中心设置页：主页 Tab 开关 + 排序
class DashboardSettingsSection extends StatefulWidget {
  const DashboardSettingsSection({super.key});

  @override
  State<DashboardSettingsSection> createState() => _DashboardSettingsSectionState();
}

class _DashboardSettingsSectionState extends State<DashboardSettingsSection> {
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: DashboardSettingsService.instance,
      builder: (context, _) {
        final service = DashboardSettingsService.instance;
        final tabs = service.tabs;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            _buildHeader(service),
            const SizedBox(height: 16),
            Text(
              '主页 Tab 管理',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 4),
            Text(
              '拖拽调整顺序，开关控制是否在主页显示',
              style: TextStyle(fontSize: 11, color: AppColors.textHint),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ReorderableListView.builder(
                buildDefaultDragHandles: false,
                padding: const EdgeInsets.only(bottom: 16),
                itemCount: tabs.length,
                onReorder: (from, to) {
                  if (to > from) to -= 1;
                  service.move(from, to);
                },
                itemBuilder: (context, index) {
                  final tab = tabs[index];
                  return _buildTabItem(tab, index, service);
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildHeader(DashboardSettingsService service) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFF6C8EFF), Color(0xFF4A6CF7)]),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(Icons.settings, size: 19, color: Colors.white),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('设置', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
              Text('自定义主页 Tab 显示与排序', style: TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
            ],
          ),
        ),
        GestureDetector(
          onTap: () => _showResetConfirm(service),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.inputBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.refresh, size: 13, color: AppColors.textSecondary),
                const SizedBox(width: 4),
                Text('重置', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTabItem(DashboardTabConfig tab, int index, DashboardSettingsService service) {
    return Container(
      key: ValueKey(tab.id),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          // 拖拽手柄（放在前面）
          ReorderableDragStartListener(
            index: index,
            child: Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Icon(Icons.drag_handle, size: 20, color: AppColors.textHint),
            ),
          ),
          // 图标
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: tab.color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(tab.icon, size: 17, color: tab.color),
          ),
          const SizedBox(width: 12),
          // 名称 + 序号
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tab.label,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: tab.visible ? AppColors.textPrimary : AppColors.textHint,
                  ),
                ),
                Text(
                  '排序第 ${index + 1} 位',
                  style: TextStyle(fontSize: 10, color: AppColors.textHint),
                ),
              ],
            ),
          ),
          // 状态标签
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: tab.visible ? const Color(0xFF2ECC71).withValues(alpha: 0.12) : AppColors.inputBg,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              tab.visible ? '显示' : '隐藏',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: tab.visible ? const Color(0xFF2ECC71) : AppColors.textHint,
              ),
            ),
          ),
          const SizedBox(width: 8),
          // 开关
          Switch(
            value: tab.visible,
            onChanged: (_) => service.toggleVisibility(tab.id),
            activeThumbColor: tab.color,
            activeTrackColor: tab.color.withValues(alpha: 0.25),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ],
      ),
    );
  }

  void _showResetConfirm(DashboardSettingsService service) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardBg,
        title: Text('重置设置', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
        content: Text('确定要恢复默认 Tab 顺序和显示状态吗？', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('取消', style: TextStyle(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () {
              service.reset();
              Navigator.of(ctx).pop();
            },
            child: const Text('确定重置', style: TextStyle(color: Colors.red, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}
