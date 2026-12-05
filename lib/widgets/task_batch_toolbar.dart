import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

class TaskBatchToolbar extends StatelessWidget {
  const TaskBatchToolbar({
    super.key,
    required this.selectedCount,
    required this.allSelected,
    required this.onToggleAll,
    required this.onComplete,
    required this.onMove,
    required this.onDelete,
    required this.onClose,
  });

  final int selectedCount;
  final bool allSelected;
  final VoidCallback onToggleAll;
  final VoidCallback? onComplete;
  final VoidCallback? onMove;
  final VoidCallback? onDelete;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 32,
      child: Row(
        children: [
          _ActionButton(
            icon: allSelected
                ? Icons.deselect_rounded
                : Icons.select_all_rounded,
            tooltip: allSelected ? '取消全选' : '全选',
            onTap: onToggleAll,
          ),
          const SizedBox(width: 6),
          Text(
            '已选 $selectedCount 项',
            style: TextStyle(
              color: selectedCount > 0
                  ? AppTheme.accentBlue
                  : AppColors.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const Spacer(),
          _ActionButton(
            icon: Icons.done_all_rounded,
            tooltip: '完成/恢复',
            onTap: onComplete,
          ),
          const SizedBox(width: 4),
          _ActionButton(
            icon: Icons.drive_file_move_outline,
            tooltip: '移动分组',
            onTap: onMove,
          ),
          const SizedBox(width: 4),
          _ActionButton(
            icon: Icons.delete_outline_rounded,
            tooltip: '删除',
            color: const Color(0xFFFF5C75),
            onTap: onDelete,
          ),
          const SizedBox(width: 4),
          _ActionButton(
            icon: Icons.close_rounded,
            tooltip: '退出批量编辑',
            onTap: onClose,
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: onTap == null
                ? Colors.transparent
                : (color ?? AppTheme.accentBlue).withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(
            icon,
            size: 17,
            color: onTap == null
                ? AppColors.textHint.withValues(alpha: 0.45)
                : color ?? AppTheme.accentBlue,
          ),
        ),
      ),
    );
  }
}
