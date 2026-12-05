import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import '../theme/app_theme.dart';
import '../theme/app_colors.dart';
import '../services/app_settings_service.dart';
import '../services/background_paste_service.dart';
import '../models/clipboard_entry.dart';
import '../services/clipboard_history_service.dart';
import 'clipboard_widgets.dart';

/// 剪贴板历史面板 - 按类型分类展示，支持复制/删除
class ClipboardSection extends StatefulWidget {
  const ClipboardSection({super.key});

  @override
  State<ClipboardSection> createState() => _ClipboardSectionState();
}

class _ClipboardSectionState extends State<ClipboardSection> {
  ClipboardType? _filter; // null = 全部
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  String _searchQuery = '';
  String? _lastFirstId;

  List<ClipboardEntry> get _all => ClipboardHistoryService.instance.entries;
  List<ClipboardEntry> get _filtered {
    var list = _all;
    if (_filter != null) {
      list = list.where((e) => e.type == _filter).toList();
    }
    final q = _searchQuery.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list.where((e) {
        final content = e.content.toLowerCase();
        final preview = (e.preview ?? '').toLowerCase();
        return content.contains(q) || preview.contains(q);
      }).toList();
    }
    return list;
  }

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    if (_all.isNotEmpty) _lastFirstId = _all.first.id;
    _startRefresh();
  }

  Timer? _refreshTimer;
  void _startRefresh() {
    _refreshTimer = Timer.periodic(const Duration(milliseconds: 800), (_) {
      if (!mounted) return;
      final wasEmpty = _lastFirstId == null;
      final currentFirstId = _filtered.isNotEmpty ? _filtered.first.id : null;
      // 新条目出现时自动滚动到顶部（用户正在搜索时不打断）
      if (currentFirstId != null &&
          currentFirstId != _lastFirstId &&
          _searchQuery.trim().isEmpty) {
        _lastFirstId = currentFirstId;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scrollController.hasClients) {
            _scrollController.animateTo(
              0,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutCubic,
            );
          }
        });
      } else if (currentFirstId != null) {
        _lastFirstId = currentFirstId;
      } else if (wasEmpty) {
        _lastFirstId = null;
      }
      setState(() {});
    });
  }

  void _onSearchChanged() {
    setState(() => _searchQuery = _searchController.text);
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  /// 点击剪贴板条目：根据设置执行复制/后台粘贴
  Future<void> _copyEntry(ClipboardEntry entry) async {
    final behavior = AppSettingsService.instance.clipboardBehavior;
    final isText = entry.type == ClipboardType.text ||
        entry.type == ClipboardType.link ||
        entry.type == ClipboardType.file;

    // 图片类型：复制并粘贴到前台
    if (!isText) {
      await ClipboardHistoryService.instance.copyToClipboard(entry);
      _showToast('正在粘贴图片...');
      await windowManager.hide();
      await Future.delayed(const Duration(milliseconds: 300));
      await BackgroundPasteService.instance.pasteCurrent(hideWindow: false);
      return;
    }

    switch (behavior) {
      case ClipboardClickBehavior.copy:
        await ClipboardHistoryService.instance.copyToClipboard(entry);
        _showToast('已复制到剪贴板');
        break;
      case ClipboardClickBehavior.paste:
        await _backgroundPaste(entry.content);
        break;
      case ClipboardClickBehavior.pasteAndCopy:
        await ClipboardHistoryService.instance.copyToClipboard(entry);
        await _backgroundPaste(entry.content);
        break;
    }
  }

  /// 后台粘贴：隐藏窗口 → 等待焦点恢复 → 模拟 Ctrl+V
  Future<void> _backgroundPaste(String text) async {
    _showToast('正在输入...');
    await windowManager.hide();
    await BackgroundPasteService.instance.pasteText(text, hideWindow: false);
  }

  Future<void> _deleteEntry(ClipboardEntry entry) async {
    await ClipboardHistoryService.instance.delete(entry.id);
    if (mounted) setState(() {});
  }

  /// 保存图片到下载目录
  Future<void> _saveImage(ClipboardEntry entry) async {
    try {
      final src = File(entry.content);
      if (!await src.exists()) {
        _showToast('图片文件不存在');
        return;
      }
      final userProfile = Platform.environment['USERPROFILE'];
      final downloadDir = Directory('$userProfile\\Downloads');
      if (!await downloadDir.exists()) await downloadDir.create(recursive: true);
      final fileName = 'apexfast_${DateTime.now().millisecondsSinceEpoch}.png';
      await src.copy('${downloadDir.path}\\$fileName');
      _showToast('已保存到下载目录');
    } catch (_) {
      _showToast('保存失败');
    }
  }

  void _clearAll() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardBg,
        title: Text('清空剪贴板历史', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
        content: Text('将删除全部 ${_all.length} 条记录，此操作不可恢复。', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('取消', style: TextStyle(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () {
              ClipboardHistoryService.instance.clear();
              Navigator.of(ctx).pop();
              if (mounted) setState(() {});
            },
            child: const Text('清空', style: TextStyle(color: Colors.red, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  void _showToast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        boxShadow: AppTheme.cardShadow,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(),
              const SizedBox(height: 12),
              _buildFilterTabs(),
              const SizedBox(height: 12),
              Expanded(child: _filtered.isEmpty ? _buildEmpty() : _buildList()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFFFFB347), Color(0xFFFF8C42)]),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(Icons.content_paste, size: 18, color: Colors.white),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('剪贴板', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
            Text('自动记录复制内容，分类管理', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
          ],
        ),
        const Spacer(),
        _buildInlineSearch(),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: _clearAll,
          child: Tooltip(
            message: '清空历史',
            child: Icon(Icons.delete_outline, size: 22, color: AppColors.textSecondary),
          ),
        ),
      ],
    );
  }

  Widget _buildInlineSearch() {
    final hasQuery = _searchQuery.trim().isNotEmpty;
    return Container(
      width: 160,
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: AppColors.inputBg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(Icons.search, size: 14, color: AppColors.textHint),
          const SizedBox(width: 6),
          Expanded(
            child: TextField(
              controller: _searchController,
              style: TextStyle(fontSize: 12, color: AppColors.textPrimary),
              decoration: InputDecoration(
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
                hintText: '搜索...',
                hintStyle: TextStyle(fontSize: 12, color: AppColors.textHint),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
            ),
          ),
          if (hasQuery)
            GestureDetector(
              onTap: () => _searchController.clear(),
              child: Icon(Icons.close, size: 12, color: AppColors.textHint),
            ),
        ],
      ),
    );
  }

  Widget _buildFilterTabs() {
    final tabs = [
      _FilterTab(label: '全部', type: null, count: _all.length),
      _FilterTab(label: '文本', type: ClipboardType.text, count: _all.where((e) => e.type == ClipboardType.text).length),
      _FilterTab(label: '链接', type: ClipboardType.link, count: _all.where((e) => e.type == ClipboardType.link).length),
      _FilterTab(label: '图片', type: ClipboardType.image, count: _all.where((e) => e.type == ClipboardType.image).length),
      _FilterTab(label: '文件', type: ClipboardType.file, count: _all.where((e) => e.type == ClipboardType.file).length),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: tabs.map((tab) {
          final active = _filter == tab.type;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _filter = tab.type;
                  _lastFirstId = _filtered.isNotEmpty ? _filtered.first.id : null;
                });
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: active ? AppTheme.accentBlue : AppColors.inputBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${tab.label} ${tab.count}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: active ? Colors.white : AppColors.textSecondary,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildEmpty() {
    final isSearching = _searchQuery.trim().isNotEmpty;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isSearching ? Icons.search_off : Icons.content_paste_off,
            size: 36,
            color: AppColors.textHint,
          ),
          const SizedBox(height: 8),
          Text(
            isSearching ? '未找到匹配内容' : '暂无剪贴板记录',
            style: TextStyle(fontSize: 13, color: AppColors.textHint),
          ),
        ],
      ),
    );
  }

  Widget _buildList() {
    return ListView.separated(
      controller: _scrollController,
      padding: const EdgeInsets.only(bottom: 8),
      itemCount: _filtered.length,
      separatorBuilder: (_, _) => const SizedBox(height: 6),
      itemBuilder: (context, index) => _buildEntryTile(_filtered[index]),
    );
  }

  Widget _buildEntryTile(ClipboardEntry entry) {
    final isImage = entry.type == ClipboardType.image;
    return GestureDetector(
      onTap: () => _copyEntry(entry),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 10, vertical: isImage ? 8 : 8),
        decoration: BoxDecoration(
          color: AppColors.inputBg,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            _buildLeading(entry),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                entry.preview ?? entry.content,
                maxLines: isImage ? 1 : 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textPrimary,
                  height: 1.3,
                ),
              ),
            ),
            if (isImage)
              HoverIconButton(
                icon: Icons.save_alt,
                color: AppColors.textSecondary,
                hoverColor: const Color(0xFF2ECC71),
                onTap: () => _saveImage(entry),
              ),
            HoverIconButton(
              icon: Icons.copy,
              color: AppColors.textSecondary,
              hoverColor: AppTheme.accentBlue,
              onTap: () => _copyEntry(entry),
            ),
            HoverIconButton(
              icon: Icons.close,
              color: AppColors.textHint,
              hoverColor: const Color(0xFFEF476F),
              onTap: () => _deleteEntry(entry),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLeading(ClipboardEntry entry) {
    if (entry.type == ClipboardType.image) {
      final file = File(entry.content);
      if (file.existsSync()) {
        return ImageThumbnail(
          file: file,
          fallback: _buildTypeIcon(entry),
          width: 230,
          height: 96,
        );
      }
    }
    return _buildTypeIcon(entry);
  }

  Widget _buildTypeIcon(ClipboardEntry entry) {
    final (icon, color, bg) = switch (entry.type) {
      ClipboardType.text => (Icons.text_fields, const Color(0xFF5B8DEF), const Color(0xFFE8F0FE)),
      ClipboardType.link => (Icons.link, const Color(0xFF4ECDC4), const Color(0xFFE0F7F5)),
      ClipboardType.image => (Icons.image, const Color(0xFFFF8C42), const Color(0xFFFFF3E0)),
      ClipboardType.file => (Icons.insert_drive_file, const Color(0xFF9B59B6), const Color(0xFFF3E5F5)),
    };
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
      child: Icon(icon, size: 18, color: color),
    );
  }
}

class _FilterTab {
  final String label;
  final ClipboardType? type;
  final int count;
  const _FilterTab({required this.label, required this.type, required this.count});
}
