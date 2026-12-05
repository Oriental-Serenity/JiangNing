/// 搜索文本匹配与评分。分值越高，结果越靠前。
class SearchMatcher {
  SearchMatcher._();

  static double scoreTitle(String text, String query) {
    final value = text.toLowerCase();
    final keyword = query.toLowerCase();
    if (value == keyword) return 1000;
    if (value.startsWith(keyword)) {
      return 500 + _lengthRatio(keyword, value) * 50;
    }

    final position = value.indexOf(keyword);
    if (position >= 0) {
      return 200 +
          (50 - position * 2).clamp(0, 50) +
          _lengthRatio(keyword, value) * 50;
    }
    if (acronym(value) == keyword) return 350;
    return 0;
  }

  static double scoreTags(Iterable<String> tags, String query) {
    final keyword = query.toLowerCase();
    var best = 0.0;
    for (final rawTag in tags) {
      final tag = rawTag.toLowerCase();
      double score = 0;
      if (tag == keyword) {
        score = 400;
      } else if (tag.startsWith(keyword)) {
        score = 300 + _lengthRatio(keyword, tag) * 30;
      } else {
        final position = tag.indexOf(keyword);
        if (position >= 0) {
          score = 180 + (30 - position).clamp(0, 30).toDouble();
        }
      }
      if (score > best) best = score;
    }
    return best;
  }

  static bool matches(String text, Iterable<String> tags, String query) {
    return scoreTitle(text, query) > 0 || scoreTags(tags, query) > 0;
  }

  static String acronym(String text) {
    final words = text
        .replaceAllMapped(
          RegExp(r'([a-z0-9])([A-Z])'),
          (match) => '${match[1]} ${match[2]}',
        )
        .split(RegExp(r'[^a-zA-Z0-9]+'))
        .where((word) => word.isNotEmpty);
    return words.map((word) => word[0].toLowerCase()).join();
  }

  static double _lengthRatio(String query, String text) {
    if (text.isEmpty) return 0;
    return query.length / text.length;
  }
}
