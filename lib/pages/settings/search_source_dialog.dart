import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import '../../models/search_item.dart';
import '../../services/custom_folder_service.dart';
import '../../services/providers/file_explorer_provider.dart';
import '../../services/unified_search_service.dart';
import '../../theme/app_colors.dart';

Future<void> showSearchSourceDialog(
  BuildContext context, {
  required String sourceId,
  required String title,
  required IconData icon,
}) async {
  final items = UnifiedSearchService.instance.indexedItemsFor(sourceId);
  final dynamicSource = items == null;
  final isFolderSource = sourceId == 'folder';

  await showDialog<void>(
    context: context,
    builder: (context) => Dialog(
      backgroundColor: AppColors.cardBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: StatefulBuilder(
        builder: (context, setState) {
          final currentItems = UnifiedSearchService.instance.indexedItemsFor(
            sourceId,
          );
          return SizedBox(
            width: 620,
            height: dynamicSource ? 210 : (isFolderSource ? 620 : 560),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: const Color(0xFF7C5CFC)
                              .withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Icon(
                          icon,
                          size: 20,
                          color: const Color(0xFF7C5CFC),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              dynamicSource
                                  ? '根据搜索内容动态生成'
                                  : '已索引 ${currentItems?.length ?? 0} 项',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: '关闭',
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close, size: 20),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  if (dynamicSource)
                    Text(
                      sourceId == 'web'
                          ? '当其他来源没有匹配结果时，根据关键词生成网页搜索入口。'
                          : '当其他来源没有匹配结果时，根据关键词生成创建待办入口。',
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.6,
                        color: AppColors.textSecondary,
                      ),
                    )
                  else if (isFolderSource)
                    Expanded(
                      child: Column(
                        children: [
                          Expanded(
                            child: _FolderRootsList(
                              items: currentItems ?? const [],
                              onDelete: (item) async {
                                final path = item.target ?? '';
                                if (path.isEmpty) return;
                                await CustomFolderService.instance.remove(path);
                                await FileExplorerProvider.instance
                                    .rebuildNow();
                                if (context.mounted) setState(() {});
                              },
                              onChanged: () {
                                if (context.mounted) setState(() {});
                              },
                            ),
                          ),
                        ],
                      ),
                    )
                  else if (currentItems == null || currentItems.isEmpty)
                    Expanded(
                      child: Center(
                        child: Text(
                          '当前没有可搜索内容',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      ),
                    )
                  else
                    Expanded(
                      child: _SearchSourceList(
                        items: currentItems,
                        showDelete: isFolderSource,
                        onDelete: isFolderSource
                            ? (item) async {
                                final path = item.target ?? '';
                                if (path.isEmpty) return;
                                await CustomFolderService.instance.remove(path);
                                if (context.mounted) setState(() {});
                              }
                            : null,
                      ),
                    ),
                  if (isFolderSource) ...[
                    const SizedBox(height: 12),
                    _AddFolderButton(
                      onAdded: () {
                        if (context.mounted) setState(() {});
                      },
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    ),
  );
}

/* class _FolderDepthSetting extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final settings = AppSettingsService.instance;
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '搜索层级',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '0 为当前文件夹，数字越大搜索越深入',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          DropdownButton<int>(
            value: settings.folderSearchDepth,
            borderRadius: BorderRadius.circular(10),
            items: List.generate(
              AppSettingsService.maxFolderSearchDepth + 1,
              (depth) =>
                  DropdownMenuItem(value: depth, child: Text('$depth 层')),
            ),
            onChanged: (depth) {
              if (depth != null) settings.setFolderSearchDepth(depth);
            },
          ),
        ],
      ),
    );
  }
} */

/// 添加自定义文件夹按钮
class _AddFolderButton extends StatelessWidget {
  final VoidCallback onAdded;

  const _AddFolderButton({required this.onAdded});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: () async {
          final dirPath = await getDirectoryPath(confirmButtonText: '选择此文件夹');
          if (dirPath == null || dirPath.isEmpty) return;
          if (!Directory(dirPath).existsSync()) return;

          // 弹出命名对话框，默认用文件夹名
          final folderName = dirPath.split(Platform.pathSeparator).last;
          if (!context.mounted) return;
          final result = await showDialog<String>(
            context: context,
            builder: (context) => AlertDialog(
              backgroundColor: AppColors.cardBg,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: const Text(
                '添加文件夹',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              content: _FolderNameDialog(initialName: folderName),
            ),
          );
          if (result == null || result.trim().isEmpty) return;
          await CustomFolderService.instance.add(result.trim(), dirPath);
          await FileExplorerProvider.instance.rebuildNow();
          onAdded();
        },
        icon: const Icon(Icons.create_new_folder_outlined, size: 20),
        label: const Text('添加文件夹'),
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFF7C5CFC),
          padding: const EdgeInsets.symmetric(vertical: 12),
          side: const BorderSide(color: Color(0x337C5CFC)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }
}

/// 文件夹命名输入框
class _FolderNameDialog extends StatefulWidget {
  final String initialName;

  const _FolderNameDialog({required this.initialName});

  @override
  State<_FolderNameDialog> createState() => _FolderNameDialogState();
}

class _FolderNameDialogState extends State<_FolderNameDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '将以该名称参与搜索：',
          style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _controller,
          autofocus: true,
          style: const TextStyle(fontSize: 14),
          decoration: InputDecoration(
            hintText: '文件夹名称',
            isDense: true,
            filled: true,
            fillColor: AppColors.inputBg,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide.none,
            ),
          ),
          onSubmitted: (value) => Navigator.of(context).pop(value),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                '取消',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(_controller.text),
              child: Text(
                '添加',
                style: TextStyle(
                  color: const Color(0xFF7C5CFC),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SearchSourceList extends StatelessWidget {
  final List<SearchItem> items;
  final bool showDelete;
  final Future<void> Function(SearchItem item)? onDelete;

  const _SearchSourceList({
    required this.items,
    this.showDelete = false,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final item = items[index];
        final isCustom =
            showDelete &&
            CustomFolderService.instance.isCustomPath(item.target ?? '');
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: AppColors.inputBg,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: item.effectiveIconBg.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  item.effectiveIcon,
                  size: 19,
                  color: item.effectiveIconBg,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (item.subtitle.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        item.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (isCustom && onDelete != null) ...[
                const SizedBox(width: 8),
                IconButton(
                  tooltip: '删除此文件夹',
                  onPressed: () => onDelete!(item),
                  icon: const Icon(Icons.close, size: 18),
                  color: AppColors.textHint,
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _FolderRootsList extends StatelessWidget {
  final List<SearchItem> items;
  final Future<void> Function(SearchItem item) onDelete;
  final VoidCallback onChanged;

  const _FolderRootsList({
    required this.items,
    required this.onDelete,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final roots = items
        .where((item) => item.metadata?['isRoot'] == true)
        .toList(growable: false);
    if (roots.isEmpty) {
      return Center(
        child: Text(
          '当前没有可遍历的文件夹',
          style: TextStyle(color: AppColors.textSecondary),
        ),
      );
    }

    return ListView.separated(
      itemCount: roots.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final root = roots[index];
        final path = root.target ?? '';
        final count = items.where((item) {
          if (item.metadata == null) return false;
          final itemPath = item.target ?? '';
          return itemPath.startsWith('$path${Platform.pathSeparator}');
        }).length;
        final isCustom = CustomFolderService.instance.isCustomPath(path);
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: AppColors.inputBg,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(
                Icons.folder_outlined,
                color: const Color(0xFFFFB347),
                size: 22,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      root.title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      path,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F8F0),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '$count',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF2BB673),
                  ),
                ),
              ),
              if (isCustom || root.metadata?['isRoot'] == true) ...[
                const SizedBox(width: 8),
                _FolderDepthPicker(
                  value: CustomFolderService.instance.searchDepthFor(path),
                  onChanged: (depth) async {
                    await CustomFolderService.instance.setSearchDepth(
                      path,
                      depth,
                    );
                    await FileExplorerProvider.instance.rebuildNow();
                    onChanged();
                  },
                ),
              ],
              if (isCustom) ...[
                const SizedBox(width: 2),
                IconButton(
                  tooltip: '删除此文件夹',
                  onPressed: () => onDelete(root),
                  icon: const Icon(Icons.close, size: 18),
                  color: AppColors.textHint,
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _FolderDepthPicker extends StatelessWidget {
  final int value;
  final Future<void> Function(int) onChanged;

  const _FolderDepthPicker({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return DropdownButton<int>(
      value: value,
      isDense: true,
      underline: const SizedBox.shrink(),
      icon: const Icon(Icons.expand_more, size: 18),
      borderRadius: BorderRadius.circular(10),
      items: List.generate(
        6,
        (depth) => DropdownMenuItem(
          value: depth,
          child: Text(depth == 0 ? '当前层' : '$depth 层'),
        ),
      ),
      onChanged: (depth) {
        if (depth != null) onChanged(depth);
      },
    );
  }
}
