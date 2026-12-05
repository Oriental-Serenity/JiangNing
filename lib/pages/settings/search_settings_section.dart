import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../services/search_settings_service.dart';
import '../../services/unified_search_service.dart';
import 'search_hint_setting.dart';
import 'search_source_dialog.dart';
import 'settings_common.dart';

class SearchSettingsSection extends StatelessWidget {
  const SearchSettingsSection({super.key});

  static const _sources = [
    _SearchSource('app', '应用', '已安装应用与系统应用', Icons.apps_outlined),
    _SearchSource(
      'setting',
      '系统设置',
      'Windows 设置与控制面板工具',
      Icons.settings_suggest_outlined,
    ),
    _SearchSource('folder', '文件夹', '常用目录与资源管理器位置', Icons.folder_outlined),
    _SearchSource('command', '内置命令', '截图、清理与系统操作', Icons.terminal_outlined),
    _SearchSource('note', '笔记', '搜索本地笔记内容', Icons.notes_outlined),
    _SearchSource('web', '网页搜索', '无匹配结果时提供网页搜索', Icons.public_outlined),
    _SearchSource('task', '创建待办', '无匹配结果时快速创建待办', Icons.add_task_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    final settings = SearchSettingsService.instance;
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => Column(
        children: [
          const SettingsCard(
            title: '搜索框',
            subtitle: '调整搜索框显示内容',
            icon: Icons.search,
            color: Color(0xFF00BFA6),
            child: SearchHintSetting(),
          ),
          const SizedBox(height: 18),
          _WebSearchPreferences(),
          const SizedBox(height: 18),
          SettingsCard(
            title: '搜索来源',
            subtitle: '选择需要参与搜索的内容',
            icon: Icons.hub_outlined,
            color: const Color(0xFF7C5CFC),
            child: Column(
              children: _sources.map((source) {
                final indexed = UnifiedSearchService.instance.indexedItemsFor(
                  source.id,
                );
                final count = indexed?.length;
                final folderRoots = source.id == 'folder' && indexed != null
                    ? indexed
                          .where((item) => item.metadata?['isRoot'] == true)
                          .map((item) => item.subtitle)
                          .where((path) => path.isNotEmpty)
                          .toList(growable: false)
                    : const <String>[];
                final sublabel = source.id == 'folder' && folderRoots.isNotEmpty
                    ? '遍历：${folderRoots.join('、')}'
                    : source.description;
                return SettingsActionRow(
                  icon: source.icon,
                  label: source.label,
                  sublabel: sublabel,
                  labelBadge: count != null
                      ? _SourceCountBadge(count: count)
                      : null,
                  onTap: () => showSearchSourceDialog(
                    context,
                    sourceId: source.id,
                    title: source.label,
                    icon: source.icon,
                  ),
                  trailing: SettingsSwitch(
                    value: settings.isEnabled(source.id),
                    onChanged: (value) =>
                        settings.setSourceEnabled(source.id, value),
                  ),
                  trailingInteractive: true,
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _WebSearchPreferences extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final settings = SearchSettingsService.instance;
    return SettingsCard(
      title: '网页搜索',
      subtitle: '选择搜索引擎和打开方式',
      icon: Icons.public,
      color: const Color(0xFF2ECC71),
      child: Column(
        children: [
          _buildChoice(
            '搜索引擎',
            [('百度', 'baidu'), ('Bing', 'bing'), ('Google', 'google')],
            settings.searchEngine,
            settings.setSearchEngine,
          ),
          const SizedBox(height: 12),
          _buildChoice(
            '打开方式',
            [('系统浏览器', 'system'), ('内置浏览器', 'builtIn')],
            settings.browserMode,
            settings.setBrowserMode,
          ),
        ],
      ),
    );
  }

  Widget _buildChoice(
    String label,
    List<(String, String)> options,
    String selected,
    ValueChanged<String> onChanged,
  ) {
    return Row(
      children: [
        SizedBox(width: 84, child: Text(label)),
        Expanded(
          child: Wrap(
            spacing: 8,
            children: options.map((item) {
              final active = item.$2 == selected;
              return GestureDetector(
                onTap: () => onChanged(item.$2),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: active ? const Color(0xFF2ECC71) : AppColors.inputBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    item.$1,
                    style: TextStyle(
                      color: active ? Colors.white : AppColors.textSecondary,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}

class _SearchSource {
  final String id;
  final String label;
  final String description;
  final IconData icon;

  const _SearchSource(this.id, this.label, this.description, this.icon);
}

/// 搜索来源已索引数量徽标（绿色圆角胶囊，参考样式）
class _SourceCountBadge extends StatelessWidget {
  final int count;

  const _SourceCountBadge({required this.count});

  @override
  Widget build(BuildContext context) {
    return Container(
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
    );
  }
}
