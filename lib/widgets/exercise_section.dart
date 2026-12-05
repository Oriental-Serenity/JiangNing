import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../services/exercise_reminder_service.dart';
import '../services/app_settings_service.dart';

/// 定时休息（锻炼提醒）界面 - 紧凑多巴胺版
class ExerciseSection extends StatefulWidget {
  const ExerciseSection({super.key});

  @override
  State<ExerciseSection> createState() => _ExerciseSectionState();
}

class _ExerciseSectionState extends State<ExerciseSection> {
  // 橙色渐变（提醒间隔 / 倒计时 / 主按钮）
  static const Gradient _orangeGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFF9A56), Color(0xFFFF6B6B)],
  );

  // 绿色渐变（休息时长）
  static const Gradient _greenGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF43E97B), Color(0xFF38F9D7)],
  );

  // 灰色渐变（禁用态）
  static Gradient get _grayGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.textHint, AppColors.textHint.withValues(alpha: 0.7)],
  );

  // 休息插画横向滚动控制器 + 焦点（支持鼠标滚轮和方向键）
  final ScrollController _bgScrollController = ScrollController();
  final FocusNode _bgFocusNode = FocusNode();

  @override
  void dispose() {
    _bgScrollController.dispose();
    _bgFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ExerciseReminderService.instance,
      builder: (context, _) {
        final service = ExerciseReminderService.instance;
        return Container(
          margin: const EdgeInsets.only(top: 4),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          decoration: BoxDecoration(
            color: AppColors.cardBg,
            borderRadius: BorderRadius.circular(16),
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(service),
                const SizedBox(height: 12),
                _buildCountdown(service),
                const SizedBox(height: 12),
                _buildIntervalSelector(service),
                const SizedBox(height: 12),
                _buildBreakDuration(service),
                const SizedBox(height: 12),
                _buildBackgroundSelector(),
                const SizedBox(height: 12),
                _buildTestButton(service),
              ],
            ),
          ),
        );
      },
    );
  }

  // ==================== 头部 ====================
  Widget _buildHeader(ExerciseReminderService service) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            gradient: service.enabled ? _orangeGradient : _grayGradient,
            borderRadius: BorderRadius.circular(AppTheme.radiusSm),
            boxShadow: service.enabled
                ? [
                    BoxShadow(
                      color: const Color(0xFFFF6B6B).withValues(alpha: 0.25),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: const Icon(Icons.directions_run, size: 19, color: Colors.white),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('定时休息提醒',
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
              const SizedBox(height: 1),
              Text(service.enabled ? '已启用 · 久坐自动提醒' : '已关闭',
                  style: TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
            ],
          ),
        ),
        Semantics(
          label: '定时休息提醒开关',
          toggled: service.enabled,
          child: Switch(
            value: service.enabled,
            onChanged: (v) => service.setEnabled(v),
            activeThumbColor: const Color(0xFFFF6B6B),
            activeTrackColor: const Color(0xFFFF6B6B).withValues(alpha: 0.25),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ),
      ],
    );
  }

  // ==================== 倒计时卡片 ====================
  Widget _buildCountdown(ExerciseReminderService service) {
    if (!service.enabled) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.inputBg,
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        ),
        child: Column(
          children: [
            Icon(Icons.notifications_off_rounded, size: 24, color: AppColors.textHint),
            const SizedBox(height: 3),
            Text('提醒已关闭', style: TextStyle(fontSize: 11.5, color: AppColors.textHint)),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFFFF9A56).withValues(alpha: 0.12),
            const Color(0xFFFF6B6B).withValues(alpha: 0.06),
          ],
        ),
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFF6B6B).withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.timer_rounded, size: 13, color: const Color(0xFFFF6B6B).withValues(alpha: 0.7)),
              const SizedBox(width: 4),
              Text('下次提醒', style: TextStyle(fontSize: 10.5, color: AppColors.textSecondary, letterSpacing: 0.5)),
            ],
          ),
          const SizedBox(height: 3),
          // 倒计时数字独立监听，每秒仅重建此节点，避免整树重建导致 AXTree pending
          ValueListenableBuilder<int>(
            valueListenable: service.countdownSeconds,
            builder: (context, seconds, _) {
              final text = _formatCountdown(seconds);
              return ExcludeSemantics(
                child: ShaderMask(
                  shaderCallback: (bounds) => const LinearGradient(
                    colors: [Color(0xFFFF9A56), Color(0xFFFF6B6B)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ).createShader(bounds),
                  child: Text(
                    text,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      fontFamily: 'monospace',
                      letterSpacing: 1,
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 2),
          Text('每 ${service.intervalMinutes} 分钟提醒一次',
              style: TextStyle(fontSize: 10, color: AppColors.textHint)),
        ],
      ),
    );
  }

  /// 格式化倒计时秒数为显示文本
  static String _formatCountdown(int seconds) {
    if (seconds < 0) return '未启用';
    if (seconds == 0) return '即将提醒';
    final m = seconds ~/ 60;
    final s = seconds % 60;
    if (m > 0) return '$m分${s.toString().padLeft(2, '0')}秒后';
    return '$s秒后';
  }

  // ==================== 提醒间隔选择 ====================
  Widget _buildIntervalSelector(ExerciseReminderService service) {
    final presets = [5, 10, 15, 30, 35, 40, 45, 50, 55, 60];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionLabel('提醒间隔', Icons.schedule_rounded, const Color(0xFFFF6B6B)),
        const SizedBox(height: 5),
        Wrap(
          spacing: 5,
          runSpacing: 5,
          children: presets.map((min) {
            final selected = service.intervalMinutes == min;
            return _buildChip(
              label: '$min 分钟',
              selected: selected,
              gradient: _orangeGradient,
              onTap: () => service.setIntervalMinutes(min),
            );
          }).toList(),
        ),
      ],
    );
  }

  // ==================== 休息时长选择 ====================
  Widget _buildBreakDuration(ExerciseReminderService service) {
    final presets = [60, 180, 300, 600, 900, 1800];
    final labels = ['1分钟', '3分钟', '5分钟', '10分钟', '15分钟', '30分钟'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionLabel('休息时长', Icons.nightlight_round, const Color(0xFF2ECC71)),
        const SizedBox(height: 5),
        Wrap(
          spacing: 5,
          runSpacing: 5,
          children: List.generate(presets.length, (i) {
            final selected = service.breakDurationSeconds == presets[i];
            return _buildChip(
              label: labels[i],
              selected: selected,
              gradient: _greenGradient,
              onTap: () => service.setBreakDurationSeconds(presets[i]),
            );
          }),
        ),
      ],
    );
  }

  // ==================== 休息插画选择 ====================
  Widget _buildBackgroundSelector() {
    return ListenableBuilder(
      listenable: AppSettingsService.instance,
      builder: (context, _) {
        final settings = AppSettingsService.instance;
        final backgrounds = AppSettingsService.instance.restBackgrounds
            .where((item) => !item.isRandom)
            .toList(growable: false);
        return Focus(
          focusNode: _bgFocusNode,
          onKeyEvent: (node, event) => _handleBgKeyEvent(event, backgrounds, settings),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildSectionLabel('休息插画', Icons.image_rounded, const Color(0xFF9B59B6)),
              const SizedBox(height: 6),
              Row(
                children: [
                  _buildModeChip(
                    label: '随机',
                    icon: Icons.shuffle_rounded,
                    selected: settings.restBackground == 'random',
                    onTap: () => settings.setRestBackground('random'),
                  ),
                  const SizedBox(width: 8),
                  _buildModeChip(
                    label: '指定',
                    icon: Icons.image_search_rounded,
                    selected: settings.restBackground == 'specified',
                    onTap: () {
                      if (settings.specifiedBackground.isNotEmpty) {
                        settings.setSpecifiedBackground(settings.specifiedBackground);
                      } else if (backgrounds.isNotEmpty) {
                        settings.setSpecifiedBackground(backgrounds.first.asset);
                      }
                    },
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 72,
                child: ScrollConfiguration(
                  behavior: _MouseDragScrollBehavior(),
                  child: ListView.separated(
                    controller: _bgScrollController,
                    scrollDirection: Axis.horizontal,
                    itemCount: backgrounds.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final bg = backgrounds[index];
                      final selected = settings.restBackground == bg.asset ||
                          (settings.restBackground == 'specified' &&
                              settings.specifiedBackground == bg.asset);
                      final excluded = settings.restBackground == 'random' &&
                          !settings.isInRandomPool(bg.asset);
                      return _buildBackgroundThumb(bg, selected, excluded: excluded);
                    },
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// 方向键切换选中插画
  KeyEventResult _handleBgKeyEvent(
    KeyEvent event,
    List<RestBackground> backgrounds,
    AppSettingsService settings,
  ) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey != LogicalKeyboardKey.arrowLeft &&
        event.logicalKey != LogicalKeyboardKey.arrowRight) {
      return KeyEventResult.ignored;
    }

    final currentIndex = backgrounds.indexWhere((b) => b.asset == settings.restBackground);
    if (currentIndex < 0) return KeyEventResult.ignored;

    final dir = event.logicalKey == LogicalKeyboardKey.arrowRight ? 1 : -1;
    final nextIndex = (currentIndex + dir) % backgrounds.length;
    final nextBg = backgrounds[nextIndex];
    settings.setRestBackground(nextBg.asset);

    // 滚动到选中项
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_bgScrollController.hasClients) return;
      final itemWidth = 96.0 + 8.0; // 缩略图宽度 + 间距
      final target = (nextIndex * itemWidth).clamp(
        0.0,
        _bgScrollController.position.maxScrollExtent,
      );
      _bgScrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    });

    return KeyEventResult.handled;
  }

  /// 插画缩略图
  Widget _buildBackgroundThumb(
    RestBackground bg,
    bool selected, {
    bool excluded = false,
  }) {
    return Semantics(
      label: bg.name,
      selected: selected,
      button: true,
      child: GestureDetector(
        onTap: () {
          final settings = AppSettingsService.instance;
          if (settings.restBackground == 'random') {
            settings.toggleRandomBgPool(bg.asset);
          } else {
            settings.setSpecifiedBackground(bg.asset);
          }
        },
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 96,
          height: 72,
          decoration: BoxDecoration(
            gradient: selected
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFFF9A56), Color(0xFFFF6B6B)],
                  )
                : null,
            color: selected ? null : AppColors.inputBg,
            borderRadius: BorderRadius.circular(10),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: const Color(0xFFFF6B6B).withValues(alpha: 0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          padding: const EdgeInsets.all(2),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: bg.isRandom
                ? Container(
                    color: selected ? Colors.transparent : AppColors.inputBg,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                     children: [
                       if (excluded)
                         Positioned.fill(
                           child: ColoredBox(color: Colors.black.withValues(alpha: 0.16)),
                         ),
                        Icon(
                          Icons.shuffle_rounded,
                          size: 20,
                          color: selected ? Colors.white : AppColors.textSecondary,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '随机',
                          style: TextStyle(
                            fontSize: 9,
                            color: selected ? Colors.white : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  )
                : Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.asset(
                        bg.asset,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.low,
                      ),
                       if (selected || excluded)
                        Positioned(
                          right: 4,
                          bottom: 4,
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.9),
                              shape: BoxShape.circle,
                            ),
                             child: Icon(
                               excluded ? Icons.block_rounded : Icons.check_rounded,
                               size: 10,
                               color: const Color(0xFFFF6B6B),
                             ),
                          ),
                        ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildModeChip({
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          gradient: selected ? _orangeGradient : null,
          color: selected ? null : AppColors.inputBg,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15,
                color: selected ? Colors.white : AppColors.textSecondary),
            const SizedBox(width: 5),
            Text(label, style: TextStyle(fontSize: 11,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : AppColors.textSecondary)),
          ],
        ),
      ),
    );
  }

  Widget _buildSpecifiedThumb(
    AppSettingsService settings,
    List<RestBackground> backgrounds,
  ) {
    final selected = settings.restBackground == 'specified';
    return GestureDetector(
      onTap: () {
        final asset = settings.specifiedBackground.isNotEmpty
            ? settings.specifiedBackground
            : backgrounds.firstWhere((item) => !item.isRandom).asset;
        settings.setSpecifiedBackground(asset);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 96,
        height: 72,
        decoration: BoxDecoration(
          gradient: selected ? _orangeGradient : null,
          color: selected ? null : AppColors.inputBg,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.image_search_rounded, size: 20,
                color: selected ? Colors.white : AppColors.textSecondary),
            Text('指定', style: TextStyle(fontSize: 9,
                color: selected ? Colors.white : AppColors.textSecondary)),
          ],
        ),
      ),
    );
  }

  // ==================== 立即休息按钮 ====================
  Widget _buildTestButton(ExerciseReminderService service) {
    return Semantics(
      label: '立即休息',
      button: true,
      child: GestureDetector(
        onTap: service.startBreakNow,
        behavior: HitTestBehavior.opaque,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            gradient: _orangeGradient,
            borderRadius: BorderRadius.circular(AppTheme.radiusSm),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFFF6B6B).withValues(alpha: 0.3),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.free_breakfast_rounded, size: 15, color: Colors.white),
              const SizedBox(width: 5),
              Text('立即休息',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white, letterSpacing: 1)),
            ],
          ),
        ),
      ),
    );
  }

  // ==================== 通用小组件 ====================

  /// 分区标题（图标 + 文字）
  Widget _buildSectionLabel(String text, IconData icon, Color color) {
    return Row(
      children: [
        Container(
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(icon, size: 11, color: color),
        ),
        const SizedBox(width: 6),
        Text(text, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
      ],
    );
  }

  /// 选项胶囊按钮
  Widget _buildChip({
    required String label,
    required bool selected,
    required Gradient gradient,
    required VoidCallback onTap,
  }) {
    return Semantics(
      label: label,
      selected: selected,
      button: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5.5),
          decoration: BoxDecoration(
            gradient: selected ? gradient : null,
            color: selected ? null : AppColors.inputBg,
            borderRadius: BorderRadius.circular(9),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: (gradient as LinearGradient).colors.last.withValues(alpha: 0.25),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: selected ? Colors.white : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}


/// 支持鼠标拖拽的滚动行为（Flutter desktop 默认 dragDevices 不含鼠标）
class _MouseDragScrollBehavior extends MaterialScrollBehavior {
  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      };
}
