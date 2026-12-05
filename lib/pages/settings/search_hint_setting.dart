import 'package:flutter/material.dart';

import '../../services/app_settings_service.dart';
import '../../theme/app_colors.dart';
import 'settings_common.dart';

/// 搜索框提示文字设置，提交或失焦时保存，避免每次输入都写入磁盘。
class SearchHintSetting extends StatefulWidget {
  const SearchHintSetting({super.key});

  @override
  State<SearchHintSetting> createState() => _SearchHintSettingState();
}

class _SearchHintSettingState extends State<SearchHintSetting> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: AppSettingsService.instance.searchHintText,
    );
    _focusNode = FocusNode()..addListener(_handleFocusChange);
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode
      ..removeListener(_handleFocusChange)
      ..dispose();
    super.dispose();
  }

  void _handleFocusChange() {
    if (!_focusNode.hasFocus) _save();
  }

  Future<void> _save() async {
    await AppSettingsService.instance.setSearchHintText(_controller.text);
    if (!mounted) return;
    final value = AppSettingsService.instance.searchHintText;
    if (_controller.text != value) {
      _controller.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      );
    }
  }

  void _reset() {
    _controller.text = AppSettingsService.defaultSearchHintText;
    _save();
  }

  @override
  Widget build(BuildContext context) {
    return SettingsActionRow(
      icon: Icons.search,
      label: '搜索框提示文字',
      sublabel: '自定义搜索框中的提示内容',
      trailing: SizedBox(
        width: 290,
        child: TextField(
          controller: _controller,
          focusNode: _focusNode,
          maxLength: 60,
          onSubmitted: (_) => _save(),
          onEditingComplete: _save,
          style: const TextStyle(fontSize: 13),
          decoration: InputDecoration(
            hintText: AppSettingsService.defaultSearchHintText,
            counterText: '',
            filled: true,
            fillColor: AppColors.inputBg,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
            suffixIcon: IconButton(
              tooltip: '恢复默认',
              icon: const Icon(Icons.restart_alt, size: 18),
              color: AppColors.textSecondary,
              onPressed: _reset,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide.none,
            ),
          ),
        ),
      ),
      trailingInteractive: true,
    );
  }
}
