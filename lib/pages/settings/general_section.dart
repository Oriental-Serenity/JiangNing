import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../services/theme_service.dart';
import '../../services/app_settings_service.dart';
import 'settings_common.dart';

/// 通用设置 section
class GeneralSettingsSection extends StatelessWidget {
  final bool showTray;
  final ValueChanged<bool> onShowTrayChanged;

  const GeneralSettingsSection({
    super.key,
    required this.showTray,
    required this.onShowTrayChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SettingsCard(
      title: '通用设置',
      subtitle: '基础功能与行为设定',
      icon: Icons.settings_outlined,
      color: const Color(0xFFFF8A3D),
      child: Column(
        children: [
          SettingsActionRow(
            icon: Icons.dark_mode_outlined,
            label: '主题模式',
            sublabel: '浅色 / 深色 / 跟随系统',
            trailing: _buildThemeSegmented(),
          ),
          SettingsActionRow(
            icon: Icons.content_paste_go,
            label: '剪贴板点击行为',
            sublabel: '点击剪贴板条目时的默认动作',
            trailing: _buildClipboardBehaviorSegmented(),
          ),
          SettingsActionRow(
            icon: Icons.notes,
            label: '笔记点击行为',
            sublabel: '点击笔记卡片时的默认动作',
            trailing: _buildNoteBehaviorSegmented(),
          ),
          SettingsActionRow(
            icon: Icons.history,
            label: '剪贴板记录最大条数',
            sublabel: '超出后自动清理最早记录',
            trailing: _buildClipboardMaxCountSlider(),
          ),
          SettingsActionRow(
            icon: Icons.notifications_active_outlined,
            label: '显示系统托盘',
            sublabel: '关闭后不显示托盘图标，关闭窗口将直接退出',
            trailing: SettingsSwitch(
              value: showTray,
              onChanged: onShowTrayChanged,
            ),
          ),
          SettingsActionRow(
            icon: Icons.update,
            label: '版本更新',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '当前版本 1.0.0',
                  style: TextStyle(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(width: 4),
                const SettingsArrowIcon(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 主题切换分段控件
  Widget _buildThemeSegmented() {
    final mode = ThemeService.instance.mode;
    final options = [
      ('浅色', ThemeModeOption.light, Icons.light_mode),
      ('深色', ThemeModeOption.dark, Icons.dark_mode),
      ('跟随系统', ThemeModeOption.system, Icons.settings_brightness),
    ];
    return Wrap(
      spacing: 6,
      children: options.map((e) {
        final selected = mode == e.$2;
        return GestureDetector(
          onTap: () => ThemeService.instance.setMode(e.$2),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: selected ? const Color(0xFF4A6CF7) : AppColors.inputBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  e.$3,
                  size: 14,
                  color: selected ? Colors.white : AppColors.textSecondary,
                ),
                const SizedBox(width: 4),
                Text(
                  e.$1,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: selected ? Colors.white : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  /// 剪贴板点击行为分段控件
  Widget _buildClipboardBehaviorSegmented() {
    final behavior = AppSettingsService.instance.clipboardBehavior;
    final options = [
      ('输入填充', ClipboardClickBehavior.paste, Icons.input),
      ('只复制', ClipboardClickBehavior.copy, Icons.copy),
      ('输入并复制', ClipboardClickBehavior.pasteAndCopy, Icons.content_paste),
    ];
    return Wrap(
      spacing: 6,
      children: options.map((e) {
        final selected = behavior == e.$2;
        return GestureDetector(
          onTap: () => AppSettingsService.instance.setClipboardBehavior(e.$2),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: selected ? const Color(0xFF4A6CF7) : AppColors.inputBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  e.$3,
                  size: 14,
                  color: selected ? Colors.white : AppColors.textSecondary,
                ),
                const SizedBox(width: 4),
                Text(
                  e.$1,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: selected ? Colors.white : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  /// 笔记点击行为分段控件
  Widget _buildNoteBehaviorSegmented() {
    final behavior = AppSettingsService.instance.noteBehavior;
    final options = [
      ('只复制', NoteClickBehavior.copy, Icons.copy),
      ('输入并复制', NoteClickBehavior.pasteAndCopy, Icons.content_paste),
    ];
    return Wrap(
      spacing: 6,
      children: options.map((e) {
        final selected = behavior == e.$2;
        return GestureDetector(
          onTap: () => AppSettingsService.instance.setNoteBehavior(e.$2),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: selected ? const Color(0xFF4A6CF7) : AppColors.inputBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  e.$3,
                  size: 14,
                  color: selected ? Colors.white : AppColors.textSecondary,
                ),
                const SizedBox(width: 4),
                Text(
                  e.$1,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: selected ? Colors.white : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  /// 剪贴板记录最大条数滑块
  Widget _buildClipboardMaxCountSlider() {
    final service = AppSettingsService.instance;
    final value = service.clipboardMaxCount.toDouble();
    const min = AppSettingsService.minClipboardMaxCount;
    const max = AppSettingsService.maxClipboardMaxCount;
    const step = AppSettingsService.clipboardMaxCountStep;
    final divisions = (max - min) ~/ step;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 160,
          child: SliderTheme(
            data: SliderThemeData(
              activeTrackColor: const Color(0xFF4A6CF7),
              inactiveTrackColor: AppColors.inputBg,
              thumbColor: Colors.white,
              overlayColor: const Color(0xFF4A6CF7).withValues(alpha: 0.12),
              trackHeight: 4,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
              valueIndicatorShape: const PaddleSliderValueIndicatorShape(),
              showValueIndicator: ShowValueIndicator.never,
            ),
            child: Slider(
              value: value,
              min: min.toDouble(),
              max: max.toDouble(),
              divisions: divisions,
              label: service.clipboardMaxCount.toString(),
              onChanged: (v) => service.setClipboardMaxCount(v.round()),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          width: 56,
          padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0xFF4A6CF7).withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            '${service.clipboardMaxCount} 条',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(0xFF4A6CF7),
            ),
          ),
        ),
      ],
    );
  }
}
