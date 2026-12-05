import 'package:flutter/material.dart';
import 'package:lpinyin/lpinyin.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// 关键词高亮文本，支持子串及中文、英文首字母匹配。
class HighlightText extends StatelessWidget {
  final String text;
  final String keyword;
  final int maxLines;
  final TextAlign align;

  const HighlightText({
    super.key,
    required this.text,
    this.keyword = '',
    this.maxLines = 1,
    this.align = TextAlign.center,
  });

  @override
  Widget build(BuildContext context) {
    final baseStyle = DefaultTextStyle.of(context).style.copyWith(
      fontSize: 13,
      fontWeight: FontWeight.w500,
      color: AppColors.textPrimary,
    );
    const highlightStyle = TextStyle(
      color: AppTheme.accentBlue,
      fontWeight: FontWeight.w700,
    );

    if (keyword.isEmpty) return _plainText(baseStyle);

    final lowerText = text.toLowerCase();
    final lowerKeyword = keyword.toLowerCase();
    final matchIndex = lowerText.indexOf(lowerKeyword);
    if (matchIndex != -1) {
      return RichText(
        maxLines: maxLines,
        textAlign: align,
        overflow: TextOverflow.ellipsis,
        text: TextSpan(
          style: baseStyle,
          children: [
            TextSpan(text: text.substring(0, matchIndex)),
            TextSpan(
              text: text.substring(matchIndex, matchIndex + keyword.length),
              style: highlightStyle,
            ),
            TextSpan(text: text.substring(matchIndex + keyword.length)),
          ],
        ),
      );
    }

    final spans = _buildInitialsHighlight(text, lowerKeyword, highlightStyle);
    if (spans == null) return _plainText(baseStyle);
    return RichText(
      maxLines: maxLines,
      textAlign: align,
      overflow: TextOverflow.ellipsis,
      text: TextSpan(style: baseStyle, children: spans),
    );
  }

  Widget _plainText(TextStyle style) {
    return Text(
      text,
      maxLines: maxLines,
      textAlign: align,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
  }

  List<TextSpan>? _buildInitialsHighlight(
    String value,
    String lowerKeyword,
    TextStyle highlightStyle,
  ) {
    final positions = <MapEntry<int, String>>[];
    var inWord = false;
    for (var index = 0; index < value.length; index++) {
      final character = value[index];
      final code = character.codeUnitAt(0);
      if (code >= 0x4E00 && code <= 0x9FFF) {
        final initial = PinyinHelper.getShortPinyin(character);
        if (initial.isNotEmpty) {
          positions.add(MapEntry(index, initial[0].toLowerCase()));
        }
        inWord = true;
      } else if (RegExp(r'[a-zA-Z]').hasMatch(character)) {
        if (!inWord) positions.add(MapEntry(index, character.toLowerCase()));
        inWord = true;
      } else {
        inWord = false;
      }
    }

    if (positions.length < lowerKeyword.length) return null;
    final initials = positions
        .take(lowerKeyword.length)
        .map((e) => e.value)
        .join();
    if (initials != lowerKeyword) return null;

    final highlightIndices = positions
        .take(lowerKeyword.length)
        .map((entry) => entry.key)
        .toSet();
    final spans = <TextSpan>[];
    final buffer = StringBuffer();
    for (var index = 0; index < value.length; index++) {
      if (!highlightIndices.contains(index)) {
        buffer.write(value[index]);
        continue;
      }
      if (buffer.isNotEmpty) {
        spans.add(TextSpan(text: buffer.toString()));
        buffer.clear();
      }
      spans.add(TextSpan(text: value[index], style: highlightStyle));
    }
    if (buffer.isNotEmpty) spans.add(TextSpan(text: buffer.toString()));
    return spans;
  }
}
