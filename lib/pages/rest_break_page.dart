import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/app_settings_service.dart';
import '../services/rest_break_session.dart';

class RestBreakPage extends StatefulWidget {
  const RestBreakPage({super.key, this.durationSeconds = 300});

  final int durationSeconds;

  @override
  State<RestBreakPage> createState() => _RestBreakPageState();
}

class _RestBreakPageState extends State<RestBreakPage> {
  static const Color _maskColor = Color(0x88000000);
  static const TextStyle _snoozeMenuTextStyle = TextStyle(
    color: Color(0xFFEAF0F5),
    fontSize: 14,
    fontWeight: FontWeight.w400,
  );

  final FocusNode _focusNode = FocusNode(debugLabel: 'rest-break');
  late final ValueNotifier<int> _countdown;
  late final DateTime _endsAt;
  late final String _backgroundAsset;
  Timer? _timer;
  Future<void>? _closeTask;
  bool _buttonHovered = false;
  bool _snoozeHovered = false;
  bool _allowPop = false;

  @override
  void initState() {
    super.initState();
    final duration = widget.durationSeconds.clamp(1, 24 * 60 * 60);
    _endsAt = DateTime.now().add(Duration(seconds: duration));
    _countdown = ValueNotifier<int>(duration);
    _backgroundAsset = _selectBackground();
    _startTimer();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _focusNode.requestFocus();
      RestBreakSession.instance.enter();
    });
  }

  String _selectBackground() {
    final settings = AppSettingsService.instance;
    if (settings.restBackground == 'specified' &&
        settings.specifiedBackground.isNotEmpty) {
      return settings.specifiedBackground;
    }
    if (settings.restBackground != 'random') return settings.restBackground;
    final backgrounds = settings.restBackgrounds
        .where((item) => !item.isRandom && settings.isInRandomPool(item.asset))
        .toList(growable: false);
    if (backgrounds.isEmpty) {
      return settings.restBackgrounds
          .firstWhere(
            (item) => !item.isRandom,
            orElse: () => const RestBackground(
              name: '默认',
              asset: 'assets/cat/rest_background.png',
            ),
          )
          .asset;
    }
    return backgrounds[Random().nextInt(backgrounds.length)].asset;
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (!mounted || _closeTask != null) return;
      final milliseconds = _endsAt.difference(DateTime.now()).inMilliseconds;
      final seconds = milliseconds <= 0 ? 0 : (milliseconds + 999) ~/ 1000;
      if (_countdown.value != seconds) _countdown.value = seconds;
      if (seconds == 0) _close();
    });
  }

  Future<void> _close([int? snoozeMinutes]) {
    return _closeTask ??= _performClose(snoozeMinutes);
  }

  Future<void> _performClose(int? snoozeMinutes) async {
    _timer?.cancel();
    await RestBreakSession.instance.exit(hideAfterRestore: true);
    if (!mounted) return;
    setState(() => _allowPop = true);
    Navigator.of(context).pop(snoozeMinutes);
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      _close();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _countdown.dispose();
    _focusNode.dispose();
    if (RestBreakSession.instance.isActive && _closeTask == null) {
      RestBreakSession.instance.exit();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _allowPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Focus(
        focusNode: _focusNode,
        autofocus: true,
        onKeyEvent: _handleKeyEvent,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: Stack(
            children: [
              const Positioned.fill(child: ColoredBox(color: _maskColor)),
              Positioned.fill(
                child: RepaintBoundary(
                  child: Image.asset(
                    _backgroundAsset,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.medium,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ),
              Positioned(top: 32, left: 32, child: _buildTimer()),
              Positioned(
                right: 40,
                bottom: 40,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildSnoozeButton(),
                    const SizedBox(width: 12),
                    _buildFinishButton(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTimer() {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 20),
        decoration: BoxDecoration(
          color: const Color(0xFF2C3E50).withValues(alpha: 0.78),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ValueListenableBuilder<int>(
              valueListenable: _countdown,
              builder: (_, seconds, _) => Text(
                _formatTime(seconds),
                style: const TextStyle(
                  fontSize: 48,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(width: 18),
            Text(
              '休息中',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: Colors.white.withValues(alpha: 0.65),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFinishButton() {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _buttonHovered = true),
      onExit: (_) => setState(() => _buttonHovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _close,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 11),
          decoration: BoxDecoration(
            color: const Color(0xFF17212B)
                .withValues(alpha: _buttonHovered ? 0.7 : 0.52),
            border: Border.all(
              color: Colors.white.withValues(
                alpha: _buttonHovered ? 0.72 : 0.42,
              ),
              width: 1,
            ),
            borderRadius: BorderRadius.circular(999),
          ),
          child: AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 160),
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: Colors.white.withValues(
                alpha: _buttonHovered ? 0.9 : 0.72,
              ),
            ),
            child: const Text('结束休息'),
          ),
        ),
      ),
    );
  }

  Widget _buildSnoozeButton() {
    return MouseRegion(
      onEnter: (_) => setState(() => _snoozeHovered = true),
      onExit: (_) => setState(() => _snoozeHovered = false),
      child: PopupMenuButton<int>(
        tooltip: '延迟休息',
        onSelected: _close,
        color: const Color(0xFF26323D),
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.black.withValues(alpha: 0.45),
        elevation: 12,
        offset: const Offset(0, -16),
        position: PopupMenuPosition.over,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        menuPadding: const EdgeInsets.symmetric(vertical: 6),
        itemBuilder: (_) => const [
          PopupMenuItem(
            value: 1,
            height: 42,
            child: Text('1 分钟后', style: _snoozeMenuTextStyle),
          ),
          PopupMenuItem(
            value: 3,
            height: 42,
            child: Text('3 分钟后', style: _snoozeMenuTextStyle),
          ),
          PopupMenuItem(
            value: 5,
            height: 42,
            child: Text('5 分钟后', style: _snoozeMenuTextStyle),
          ),
        ],
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
          decoration: BoxDecoration(
            color: const Color(0xFF17212B)
                .withValues(alpha: _snoozeHovered ? 0.7 : 0.52),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.snooze_rounded,
                size: 17,
                color: Colors.white.withValues(
                  alpha: _snoozeHovered ? 0.9 : 0.72,
                ),
              ),
              const SizedBox(width: 7),
              Text(
                '延迟休息',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                  color: Colors.white.withValues(
                    alpha: _snoozeHovered ? 0.9 : 0.72,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatTime(int seconds) {
    final minutes = seconds ~/ 60;
    final remainder = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:'
        '${remainder.toString().padLeft(2, '0')}';
  }
}
