import '../models/search_item.dart';

/// 搜索提供者抽象接口
/// 每种搜索源（应用/设置/文件夹/命令）实现此接口
abstract class SearchProvider {
  /// 提供者唯一标识
  String get id;

  /// 异步初始化（扫描、加载索引等）
  Future<void> init();

  /// 同步内存搜索（调用前需确保 init 已完成）
  List<SearchItem> search(String keyword);

  /// 激活选中项（启动应用 / 打开设置 / 执行命令等）
  Future<void> activate(SearchItem item);

  /// 提供者是否已初始化
  bool get ready;

  /// 当前来源已建立索引的内容，用于设置页统计与预览。
  List<SearchItem> get indexedItems => const [];
}
