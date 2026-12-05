/// 剪贴板内容类型
enum ClipboardType {
  text,   // 普通文本
  link,   // 链接
  image,  // 图片
  file,   // 文件路径
}

/// 剪贴板历史条目
class ClipboardEntry {
  final String id;
  final ClipboardType type;
  final String content;       // 文本内容 / 图片路径 / 文件路径
  final String? preview;      // 预览文本（截断后的内容）
  final int timestamp;        // 复制时间（毫秒）

  const ClipboardEntry({
    required this.id,
    required this.type,
    required this.content,
    this.preview,
    required this.timestamp,
  });

  factory ClipboardEntry.create({
    required ClipboardType type,
    required String content,
    String? preview,
  }) {
    return ClipboardEntry(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      type: type,
      content: content,
      preview: preview ?? _makePreview(content),
      timestamp: DateTime.now().millisecondsSinceEpoch,
    );
  }

  static String _makePreview(String content) {
    final lines = content.split('\n').where((l) => l.trim().isNotEmpty);
    final first = lines.isNotEmpty ? lines.first.trim() : content.trim();
    return first.length > 60 ? '${first.substring(0, 60)}...' : first;
  }

  /// 智能时间显示
  String get displayTime {
    final now = DateTime.now();
    final dt = DateTime.fromMillisecondsSinceEpoch(timestamp);
    final diff = now.difference(dt);
    if (diff.inSeconds < 60) return '刚刚';
    if (diff.inMinutes < 60) return '${diff.inMinutes}分钟前';
    if (diff.inHours < 24) return '${diff.inHours}小时前';
    return '${dt.month}/${dt.day} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.index,
        'content': content,
        'preview': preview,
        'timestamp': timestamp,
      };

  factory ClipboardEntry.fromJson(Map<String, dynamic> json) => ClipboardEntry(
        id: json['id'] as String,
        type: ClipboardType.values[json['type'] as int],
        content: json['content'] as String,
        preview: json['preview'] as String?,
        timestamp: json['timestamp'] as int,
      );
}
