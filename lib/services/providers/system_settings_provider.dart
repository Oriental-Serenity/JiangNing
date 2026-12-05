import 'dart:io';

import 'package:flutter/material.dart';
import 'package:lpinyin/lpinyin.dart';

import '../../models/search_item.dart';
import '../app_launcher_service.dart';
import '../search_provider.dart';
import 'windows_system_catalog.dart';

/// Windows 系统设置搜索提供者
/// 通过 ms-settings: URI 协议直接打开对应设置页
/// 支持中文、拼音首字母（sy）、拼音全拼（shengyin）匹配
class SystemSettingsProvider implements SearchProvider {
  SystemSettingsProvider._();
  static final SystemSettingsProvider instance = SystemSettingsProvider._();

  @override
  String get id => 'setting';

  @override
  bool ready = false;

  /// 预构建的设置页索引（小写名称 + 中文别名 + 拼音 + URI）
  final List<_SettingEntry> _index = [];

  /// 常用设置页定义（名称 / 中文关键词 / ms-settings URI / 图标）
  static final List<WindowsSettingDefinition> _definitions = [
    WindowsSettingDefinition(
      '设置',
      ['设置', 'settings', '系统设置'],
      'ms-settings:',
      Icons.settings,
    ),
    _SettingDef(
      '显示',
      ['显示', 'display', '分辨率', '屏幕'],
      'ms-settings:display',
      Icons.monitor,
    ),
    _SettingDef(
      '声音',
      ['声音', 'sound', '音频', '音量', '扬声器', '麦克风'],
      'ms-settings:sound',
      Icons.volume_up,
    ),
    _SettingDef(
      '通知',
      ['通知', 'notification', '消息提醒'],
      'ms-settings:notifications',
      Icons.notifications,
    ),
    _SettingDef(
      '专注助手',
      ['专注', 'focus', '免打扰'],
      'ms-settings:quiethours',
      Icons.center_focus_strong,
    ),
    _SettingDef(
      '电源和睡眠',
      ['电源', 'power', '睡眠', 'sleep', '电池', 'battery'],
      'ms-settings:powersleep',
      Icons.power,
    ),
    _SettingDef(
      '存储',
      ['存储', 'storage', '磁盘', '空间', '清理'],
      'ms-settings:storagesense',
      Icons.sd_storage,
    ),
    _SettingDef(
      '剪贴板',
      ['剪贴板', 'clipboard', '复制粘贴'],
      'ms-settings:clipboard',
      Icons.content_paste,
    ),
    _SettingDef(
      '远程桌面',
      ['远程桌面', 'remote', 'rdp'],
      'ms-settings:remotedesktop',
      Icons.desktop_windows,
    ),
    _SettingDef(
      '关于',
      ['关于', 'about', '系统信息', '电脑信息'],
      'ms-settings:about',
      Icons.info,
    ),
    _SettingDef(
      'WiFi',
      ['wifi', '无线', 'wlan', '无线网络'],
      'ms-settings:network-wifi',
      Icons.wifi,
    ),
    _SettingDef(
      '以太网',
      ['以太网', 'ethernet', '有线网络'],
      'ms-settings:network-ethernet',
      Icons.settings_ethernet,
    ),
    _SettingDef(
      '蓝牙',
      ['蓝牙', 'bluetooth'],
      'ms-settings:bluetooth',
      Icons.bluetooth,
    ),
    _SettingDef(
      '飞行模式',
      ['飞行模式', 'airplane', 'flight'],
      'ms-settings:network-airplanemode',
      Icons.airplanemode_active,
    ),
    _SettingDef(
      'VPN',
      ['vpn', '虚拟专用网络'],
      'ms-settings:network-vpn',
      Icons.vpn_lock,
    ),
    _SettingDef(
      '移动热点',
      ['热点', 'hotspot', '移动热点'],
      'ms-settings:network-mobilehotspot',
      Icons.wifi_tethering,
    ),
    _SettingDef('代理', ['代理', 'proxy'], 'ms-settings:network-proxy', Icons.http),
    _SettingDef(
      '打印机',
      ['打印机', 'printer', '扫描仪', 'scanner'],
      'ms-settings:printers',
      Icons.print,
    ),
    _SettingDef(
      '鼠标',
      ['鼠标', 'mouse'],
      'ms-settings:mousetouchpad',
      Icons.mouse,
    ),
    _SettingDef(
      '触摸板',
      ['触摸板', 'touchpad', '触控板'],
      'ms-settings:devices-touchpad',
      Icons.touch_app,
    ),
    _SettingDef(
      '相机',
      ['相机', 'camera', '摄像头'],
      'ms-settings:camera',
      Icons.photo_camera,
    ),
    _SettingDef(
      '背景',
      ['背景', 'background', '壁纸', 'wallpaper'],
      'ms-settings:personalization-background',
      Icons.wallpaper,
    ),
    _SettingDef(
      '颜色',
      ['颜色', 'color', '主题色', '深色模式'],
      'ms-settings:personalization-colors',
      Icons.palette,
    ),
    _SettingDef(
      '主题',
      ['主题', 'theme'],
      'ms-settings:personalization-themes',
      Icons.style,
    ),
    _SettingDef(
      '锁屏',
      ['锁屏', 'lock', '屏保'],
      'ms-settings:lockscreen',
      Icons.lock,
    ),
    _SettingDef('任务栏', ['任务栏', 'taskbar'], 'ms-settings:taskbar', Icons.dock),
    _SettingDef(
      '开始菜单',
      ['开始', 'start', '开始菜单'],
      'ms-settings:personalization-start',
      Icons.start,
    ),
    _SettingDef(
      '已安装应用',
      ['已安装应用', '应用管理', '卸载', 'apps'],
      'ms-settings:appsfeatures',
      Icons.apps,
    ),
    _SettingDef(
      '启动项',
      ['启动项', 'startup', '开机启动'],
      'ms-settings:startupapps',
      Icons.rocket_launch,
    ),
    _SettingDef(
      '账户',
      ['账户', 'account', '用户'],
      'ms-settings:accounts',
      Icons.person,
    ),
    _SettingDef(
      '登录选项',
      ['登录', 'signin', '密码', 'pin', '指纹', '面部'],
      'ms-settings:signinoptions',
      Icons.login,
    ),
    _SettingDef(
      '日期和时间',
      ['日期', '时间', 'date', 'time', '时区'],
      'ms-settings:dateandtime',
      Icons.schedule,
    ),
    _SettingDef(
      '区域',
      ['区域', 'region', '地区', '格式'],
      'ms-settings:regionformatting',
      Icons.public,
    ),
    _SettingDef(
      '语言',
      ['语言', 'language', '输入法'],
      'ms-settings:regionlanguage',
      Icons.language,
    ),
    _SettingDef(
      '游戏模式',
      ['游戏模式', 'gamemode', '游戏'],
      'ms-settings:gaming-gamemode',
      Icons.sports_esports,
    ),
    _SettingDef(
      'Xbox Game Bar',
      ['gamebar', '游戏栏', 'xbox'],
      'ms-settings:gaming-xboxgamingbar',
      Icons.videogame_asset,
    ),
    _SettingDef(
      '辅助功能',
      ['辅助功能', 'accessibility', '无障碍'],
      'ms-settings:easeofaccess',
      Icons.accessibility,
    ),
    _SettingDef(
      '放大镜',
      ['放大镜', 'magnifier'],
      'ms-settings:easeofaccess-magnifier',
      Icons.zoom_in,
    ),
    _SettingDef(
      '讲述人',
      ['讲述人', 'narrator', '屏幕阅读器'],
      'ms-settings:easeofaccess-narrator',
      Icons.record_voice_over,
    ),
    _SettingDef(
      '隐私',
      ['隐私', 'privacy'],
      'ms-settings:privacy',
      Icons.privacy_tip,
    ),
    _SettingDef(
      '位置',
      ['位置', 'location', '定位'],
      'ms-settings:privacy-location',
      Icons.location_on,
    ),
    _SettingDef(
      'Windows 更新',
      ['更新', 'update', 'windows更新', '系统更新'],
      'ms-settings:windowsupdate',
      Icons.update,
    ),
    _SettingDef(
      '网络状态',
      ['网络状态', 'network', '网络'],
      'ms-settings:network-status',
      Icons.network_check,
    ),
    ...windowsAdditionalModernSettings,
    ...windowsClassicSettings,
  ];

  @override
  Future<void> init() async {
    if (ready) return;
    _buildIndex();
    ready = true;
  }

  /// 预构建小写索引 + 拼音索引
  void _buildIndex() {
    _index
      ..clear()
      ..addAll(
        _definitions.map((def) {
          // 拼音首字母，如 "声音" -> "sy"
          final pinyinInitials = PinyinHelper.getShortPinyin(def.name)
              .toLowerCase();
          // 拼音全拼（去空格），如 "声音" -> "shengyin"
          final pinyinFull = PinyinHelper.getPinyin(
            def.name,
            format: PinyinFormat.WITHOUT_TONE,
          ).replaceAll(' ', '').toLowerCase();

          return _SettingEntry(
            name: def.name,
            nameLower: def.name.toLowerCase(),
            keywordsLower: def.keywords.map((k) => k.toLowerCase()).toList(),
            pinyinInitials: pinyinInitials,
            pinyinFull: pinyinFull,
            target: def.target,
            category: def.category,
            executable: def.executable,
            arguments: def.arguments,
            icon: def.icon,
            iconPath: _systemIconPath(def.nativeIconFile),
          );
        }),
      );
  }

  @override
  List<SearchItem> search(String keyword) {
    final kw = keyword.trim().toLowerCase();
    if (kw.isEmpty) return [];

    final results = <SearchItem>[];
    for (final entry in _index) {
      // 匹配名称、关键词、拼音首字母、拼音全拼
      bool matched =
          entry.nameLower.contains(kw) ||
          entry.keywordsLower.any((k) => k.contains(kw));

      // 拼音首字母匹配
      if (!matched &&
          entry.pinyinInitials.isNotEmpty &&
          entry.pinyinInitials.contains(kw)) {
        matched = true;
      }

      // 拼音全拼匹配（短关键词<=2只做前缀匹配，避免跨字误匹配）
      if (!matched && entry.pinyinFull.isNotEmpty) {
        final fullMatch = kw.length <= 2
            ? entry.pinyinFull.startsWith(kw)
            : entry.pinyinFull.contains(kw);
        if (fullMatch) matched = true;
      }

      if (matched) {
        results.add(
          SearchItem(
            id: 'setting:${entry.launchKey}',
            title: entry.name,
            subtitle: entry.category,
            category: SearchCategory.setting,
            icon: entry.icon,
            iconPath: entry.iconPath,
            target: entry.target,
            metadata: entry.executable == null
                ? null
                : {
                    'executable': entry.executable,
                    'arguments': entry.arguments,
                  },
            searchTags: [
              entry.nameLower,
              ...entry.keywordsLower,
              if (entry.pinyinInitials.isNotEmpty) entry.pinyinInitials,
              if (entry.pinyinFull.isNotEmpty) entry.pinyinFull,
            ],
          ),
        );
      }
    }
    return results;
  }

  @override
  Future<void> activate(SearchItem item) async {
    try {
      final executable = item.metadata?['executable'] as String?;
      if (executable != null) {
        final arguments =
            (item.metadata?['arguments'] as List?)
                ?.map((value) => value.toString())
                .toList() ??
            const <String>[];
        await Process.start(executable, arguments);
        await AppLauncherService.instance.addToRecent(item);
        return;
      }
      final target = item.target;
      if (target == null || target.isEmpty) return;
      await Process.start('cmd', ['/c', 'start', '', target], runInShell: true);
      await AppLauncherService.instance.addToRecent(item);
    } catch (_) {
      // 打开失败静默处理
    }
  }

  @override
  List<SearchItem> get indexedItems => _index
      .map(
        (entry) => SearchItem(
          id: 'setting:${entry.launchKey}',
          title: entry.name,
          subtitle: entry.category,
          category: SearchCategory.setting,
          icon: entry.icon,
          iconPath: entry.iconPath,
          target: entry.target,
        ),
      )
      .toList(growable: false);

  String? _systemIconPath(String? fileName) {
    if (fileName == null || fileName.isEmpty) return null;
    final windowsDirectory = Platform.environment['WINDIR'] ?? r'C:\Windows';
    return '$windowsDirectory\\System32\\$fileName';
  }
}

/// 设置页定义
class _SettingDef extends WindowsSettingDefinition {
  const _SettingDef(super.name, super.keywords, super.target, super.icon);
}

/// 设置页索引条目（预构建小写 + 拼音，避免搜索时重复转换）
class _SettingEntry {
  final String name;
  final String nameLower;
  final List<String> keywordsLower;
  final String pinyinInitials;
  final String pinyinFull;
  final String target;
  final String category;
  final String? executable;
  final List<String> arguments;
  final IconData icon;
  final String? iconPath;

  String get launchKey =>
      executable == null ? target : '$executable ${arguments.join(' ')}';

  const _SettingEntry({
    required this.name,
    required this.nameLower,
    required this.keywordsLower,
    required this.pinyinInitials,
    required this.pinyinFull,
    required this.target,
    required this.category,
    required this.executable,
    required this.arguments,
    required this.icon,
    required this.iconPath,
  });
}
