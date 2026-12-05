import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../services/app_settings_service.dart';
import '../../services/data_manager_service.dart';
import 'settings_common.dart';

/// 快捷键设置 section - 支持点击录制新快捷键
class ShortcutSettingsSection extends StatefulWidget {
  const ShortcutSettingsSection({super.key});

  @override
  State<ShortcutSettingsSection> createState() =>
      _ShortcutSettingsSectionState();
}

class _ShortcutSettingsSectionState extends State<ShortcutSettingsSection> {
  bool _isRecording = false;
  final FocusNode _focusNode = FocusNode();

  @override
  void dispose() {
    _focusNode.dispose();
    if (_isRecording) {
      AppSettingsService.instance.resumeToggleHotKey();
    }
    super.dispose();
  }

  Future<void> _startRecording() async {
    await AppSettingsService.instance.suspendToggleHotKey();
    if (!mounted) return;
    setState(() => _isRecording = true);
    _focusNode.requestFocus();
  }

  Future<void> _cancelRecording() async {
    if (!_isRecording) return;
    await AppSettingsService.instance.resumeToggleHotKey();
    if (mounted) setState(() => _isRecording = false);
  }

  Future<void> _saveRecording(String stored) async {
    await AppSettingsService.instance.setToggleHotKey(stored);
    await AppSettingsService.instance.resumeToggleHotKey();
    if (!mounted) return;
    setState(() => _isRecording = false);
    _showToast('快捷键已更新为 ${HotKeyHelper.format(stored)}');
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (!_isRecording) return KeyEventResult.ignored;
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    // Escape 取消录制
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      _cancelRecording();
      return KeyEventResult.handled;
    }
    // 忽略纯修饰键按下
    if (event.logicalKey == LogicalKeyboardKey.control ||
        event.logicalKey == LogicalKeyboardKey.shift ||
        event.logicalKey == LogicalKeyboardKey.alt ||
        event.logicalKey == LogicalKeyboardKey.meta) {
      return KeyEventResult.ignored;
    }
    final keyName = HotKeyHelper.fromLogicalKey(event.logicalKey);
    if (keyName == null) return KeyEventResult.ignored;

    final modifiers = <String>[];
    if (HardwareKeyboard.instance.isControlPressed) modifiers.add('ctrl');
    if (HardwareKeyboard.instance.isShiftPressed) modifiers.add('shift');
    if (HardwareKeyboard.instance.isAltPressed) modifiers.add('alt');
    if (HardwareKeyboard.instance.isMetaPressed) modifiers.add('meta');

    // 至少需要一个修饰键，避免误设单键
    if (modifiers.isEmpty) {
      _showToast('需包含 Ctrl / Shift / Alt 中的至少一个修饰键', isError: true);
      return KeyEventResult.handled;
    }

    final stored = [...modifiers, keyName].join('+');
    _saveRecording(stored);
    return KeyEventResult.handled;
  }

  void _onFocusChange(bool hasFocus) {
    // 录制中失去焦点（点击其他区域）自动取消
    if (_isRecording && !hasFocus) {
      _cancelRecording();
    }
  }

  void _showToast(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
        backgroundColor: isError
            ? const Color(0xFFEF476F)
            : AppColors.textPrimary,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppSettingsService.instance,
      builder: (context, _) {
        return SettingsCard(
          title: '快捷键',
          subtitle: '自定义你的操作快捷键',
          icon: Icons.keyboard_outlined,
          color: const Color(0xFF00C2A8),
          child: Focus(
            focusNode: _focusNode,
            onKeyEvent: _onKeyEvent,
            onFocusChange: _onFocusChange,
            child: Column(
              children: [
                _buildShortcutRow(),
                const SizedBox(height: 6),
                _buildHintText(),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildShortcutRow() {
    final current = AppSettingsService.instance.toggleHotKey;
    final isDefault = current == AppSettingsService.defaultToggleHotKey;
    final display = HotKeyHelper.format(current);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Icon(Icons.open_in_new, size: 20, color: AppColors.textSecondary),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '打开/关闭对话框',
                  style: TextStyle(
                    fontSize: 14,
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (!isDefault && !_isRecording) ...[
                  const SizedBox(height: 2),
                  Text(
                    '默认 ${HotKeyHelper.format(AppSettingsService.defaultToggleHotKey)}',
                    style: TextStyle(fontSize: 11, color: AppColors.textHint),
                  ),
                ],
              ],
            ),
          ),
          GestureDetector(
            onTap: _isRecording ? null : _startRecording,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: _isRecording
                    ? AppTheme.accentBlue.withValues(alpha: 0.12)
                    : AppColors.inputBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                _isRecording ? '按下新快捷键…' : display,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _isRecording
                      ? AppTheme.accentBlue
                      : AppColors.textSecondary,
                  fontFamily: 'monospace',
                ),
              ),
            ),
          ),
          if (_isRecording) ...[
            const SizedBox(width: 10),
            GestureDetector(
              onTap: _cancelRecording,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.inputBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '取消',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ] else if (!isDefault) ...[
            const SizedBox(width: 8),
            GestureDetector(
              onTap: () async {
                await AppSettingsService.instance.resetToggleHotKey();
                if (mounted) _showToast('已恢复默认快捷键');
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.inputBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.refresh,
                      size: 13,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '重置',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildHintText() {
    return Padding(
      padding: const EdgeInsets.only(left: 34, bottom: 8),
      child: Text(
        _isRecording ? '按 Esc 取消，需包含 Ctrl / Shift / Alt 修饰键' : '点击右侧按键可重新录制',
        style: TextStyle(fontSize: 11, color: AppColors.textHint),
      ),
    );
  }
}

/// 数据管理设置 section
class PrivacySettingsSection extends StatefulWidget {
  const PrivacySettingsSection({super.key});

  @override
  State<PrivacySettingsSection> createState() => _PrivacySettingsSectionState();
}

class _PrivacySettingsSectionState extends State<PrivacySettingsSection> {
  bool _busy = false;

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        duration: const Duration(seconds: 3),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<bool> _confirm(String title, String content, String action) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: AppColors.cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          title,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        content: Text(
          content,
          style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: Text('取消', style: TextStyle(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: Text(
              action,
              style: TextStyle(
                color: AppColors.danger,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _handleExport() async {
    if (_busy) return;
    setState(() => _busy = true);
    final r = await DataManagerService.instance.exportAll();
    setState(() => _busy = false);
    _showSnack(r.message);
  }

  Future<void> _handleImport() async {
    if (_busy) return;
    setState(() => _busy = true);
    final r = await DataManagerService.instance.importFromFile(mode: ImportMode.smart);
    setState(() => _busy = false);
    _showSnack(r.message);
  }

  Future<void> _handleClear() async {
    if (_busy) return;
    final ok = await _confirm(
      '清除本地数据',
      '将清除全部本地数据（任务、笔记、使用记录、剪贴板历史与设置），不可恢复。确定继续吗？',
      '清除',
    );
    if (!ok) return;
    setState(() => _busy = true);
    final r = await DataManagerService.instance.clearAllData();
    setState(() => _busy = false);
    _showSnack(r.message);
    if (r.ok) {
      // 稍作停留展示提示后自动重启应用
      await Future<void>.delayed(const Duration(milliseconds: 900));
      await DataManagerService.instance.restartApp();
    }
  }

  @override
  Widget build(BuildContext context) {
    final spinner = const SizedBox(
      width: 18,
      height: 18,
      child: CircularProgressIndicator(strokeWidth: 2),
    );
    return SettingsCard(
      title: '数据管理',
      subtitle: '管理你的数据和隐私设置',
      icon: Icons.security_outlined,
      color: const Color(0xFF22C55E),
      child: Column(
        children: [
          SettingsActionRow(
            icon: Icons.upload_outlined,
            label: '导出数据',
            sublabel: '将任务、笔记与设置导出为备份文件',
            trailing: _busy ? spinner : const SettingsArrowIcon(),
            onTap: _handleExport,
          ),
          SettingsActionRow(
            icon: Icons.download_outlined,
            label: '导入数据',
            sublabel: '从备份文件智能合并恢复',
            trailing: _busy ? spinner : const SettingsArrowIcon(),
            onTap: _handleImport,
          ),
          SettingsActionRow(
            icon: Icons.delete_outline,
            label: '清除本地数据',
            sublabel: '清除全部本地缓存、历史记录与设置',
            trailing: _busy ? spinner : const SettingsArrowIcon(),
            onTap: _handleClear,
            isDestructive: true,
          ),
        ],
      ),
    );
  }
}

/// 关于我们 section
class AboutSettingsSection extends StatelessWidget {
  const AboutSettingsSection({super.key});

  @override
  Widget build(BuildContext context) {
    return SettingsCard(
      title: '关于我们',
      subtitle: '了解更多产品信息',
      icon: Icons.info_outline,
      color: const Color(0xFF64748B),
      child: Column(
        children: [
          const SizedBox(height: 20),
          Center(
            child: Column(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Image.asset(
                    'assets/app_icon.png',
                    width: 64,
                    height: 64,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'ApexFast',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '版本 1.0.0',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const SettingsActionRow(
            icon: Icons.description_outlined,
            label: '用户协议',
            trailing: SettingsArrowIcon(),
          ),
          const SettingsActionRow(
            icon: Icons.privacy_tip_outlined,
            label: '隐私政策',
            trailing: SettingsArrowIcon(),
          ),
          const SettingsActionRow(
            icon: Icons.star_border,
            label: '给我们评分',
            trailing: SettingsArrowIcon(),
          ),
          const SettingsActionRow(
            icon: Icons.help_outline,
            label: '帮助与反馈',
            trailing: SettingsArrowIcon(),
          ),
        ],
      ),
    );
  }
}
