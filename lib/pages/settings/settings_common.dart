import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../theme/app_colors.dart';

/// 设置卡片容器
class SettingsCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final Widget child;

  const SettingsCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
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
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, size: 18, color: color),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),
            child,
          ],
        ),
      ),
    );
  }
}

/// 设置行（图标 + 标签 + 右侧控件），Material InkWell 自然悬停 + 波纹反馈
class SettingsActionRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? sublabel;
  final Widget trailing;
  final Widget? labelBadge;
  final VoidCallback? onTap;
  final bool isDestructive;
  final bool trailingInteractive;

  const SettingsActionRow({
    super.key,
    required this.icon,
    required this.label,
    this.sublabel,
    required this.trailing,
    this.labelBadge,
    this.onTap,
    this.isDestructive = false,
    this.trailingInteractive = false,
  });

  @override
  Widget build(BuildContext context) {
    final hoverColor = isDestructive
        ? const Color(0xFFFFE8E8)
        : AppColors.inputBg;
    final splashColor = isDestructive
        ? Colors.red.withValues(alpha: 0.06)
        : AppTheme.accentBlue.withValues(alpha: 0.06);

    final content = Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isDestructive ? const Color(0xFFFFF0F0) : AppColors.inputBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 17,
                color: isDestructive ? Colors.red : AppColors.textSecondary),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Flexible(child: Text(label, style: TextStyle(fontSize: 15,
                      color: isDestructive ? Colors.red : AppColors.textPrimary,
                      fontWeight: FontWeight.w500))),
                  if (labelBadge != null) ...[const SizedBox(width: 8), labelBadge!],
                ]),
                if (sublabel != null) ...[
                  const SizedBox(height: 2),
                  Text(sublabel!, style: TextStyle(fontSize: 12, color: AppColors.textHint)),
                ],
              ],
            ),
          ),
          if (!trailingInteractive) trailing,
        ],
      ),
    );

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: trailingInteractive ? null : onTap,
        hoverColor: hoverColor,
        splashColor: splashColor,
        hoverDuration: const Duration(milliseconds: 150),
        child: trailingInteractive
            ? Row(
                children: [
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: onTap,
                      hoverColor: hoverColor,
                      splashColor: splashColor,
                      child: content,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: trailing,
                  ),
                ],
              )
            : content,
      ),
    );
  }
}

/// 设置开关
class SettingsSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;

  const SettingsSwitch({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onChanged(!value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: 54,
        height: 32,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: value
              ? AppTheme.accentBlue.withValues(alpha: 0.25)
              : AppColors.inputBg,
          borderRadius: BorderRadius.circular(999),
        ),
        alignment: value ? Alignment.centerRight : Alignment.centerLeft,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: value ? AppTheme.accentBlue : AppColors.textHint,
            shape: BoxShape.circle,
          ),
        ),
      ),
    );
  }
}

/// 右侧箭头图标
class SettingsArrowIcon extends StatelessWidget {
  const SettingsArrowIcon({super.key});

  @override
  Widget build(BuildContext context) {
    return Icon(Icons.chevron_right, size: 20, color: AppColors.textHint);
  }
}
