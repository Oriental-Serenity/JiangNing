import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../widgets/note_section.dart';
import '../widgets/task_section.dart';
import '../services/auth_service.dart';
import '../services/cloud_sync_service.dart';
import '../services/data_manager_service.dart';
import 'login_page.dart';
import '../services/task_widget_service.dart';

/// Android 外壳。待办和笔记直接复用桌面端区域，确保两端视觉和行为一致。
class MobileShellPage extends StatefulWidget {
  const MobileShellPage({super.key});

  @override
  State<MobileShellPage> createState() => _MobileShellPageState();
}

class _MobileShellPageState extends State<MobileShellPage>
    with WidgetsBindingObserver {
  int _index = 0;
  bool _syncing = false;
  final PageController _pageController = PageController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pageController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && AuthService.instance.isLoggedIn) {
      CloudSyncService.instance.syncNow();
    }
  }

  Future<void> _sync() async {
    if (!AuthService.instance.isLoggedIn) {
      await Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const LoginPage()));
      return;
    }
    setState(() => _syncing = true);
    await CloudSyncService.instance.syncNow();
    if (!mounted) return;
    setState(() => _syncing = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          CloudSyncService.instance.lastError == null
              ? CloudSyncService.instance.lastSyncSummary
              : '同步失败，请检查网络',
        ),
      ),
    );
  }

  void _onTabSelected(int value) {
    setState(() => _index = value);
    _pageController.animateToPage(
      value,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.pageBg,
      body: SafeArea(
        child: Column(
          children: [
            _buildTopBar(),
            Expanded(
              child: PageView(
                controller: _pageController,
                onPageChanged: (i) => setState(() => _index = i),
                children: const [
                  Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: TaskSection()),
                  Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: NoteSection()),
                  _SettingsPanel(),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _onTabSelected,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.check_circle_outline),
            selectedIcon: Icon(Icons.check_circle),
            label: '待办任务',
          ),
          NavigationDestination(
            icon: Icon(Icons.notes_outlined),
            selectedIcon: Icon(Icons.notes),
            label: '笔记备忘',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: '设置',
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
      child: Row(
        children: [
          const Text(
            'ApexFast',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
              color: Color(0xFF1F2430),
            ),
          ),
          const Spacer(),
          IconButton(
            tooltip: '立即同步',
            onPressed: _syncing ? null : _sync,
            icon: _syncing
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.sync, size: 20),
          ),
        ],
      ),
    );
  }
}

/// 设置面板（移动端）
class _SettingsPanel extends StatefulWidget {
  const _SettingsPanel();

  @override
  State<_SettingsPanel> createState() => _SettingsPanelState();
}

class _SettingsPanelState extends State<_SettingsPanel> {
  double _widgetAlpha = 90;

  @override
  void initState() {
    super.initState();
    TaskWidgetService.getAlpha().then((v) {
      if (mounted) setState(() => _widgetAlpha = v.toDouble().clamp(20, 100));
    });
  }

  Future<void> _sync() async {
    if (!AuthService.instance.isLoggedIn) {
      await Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const LoginPage()));
      return;
    }
    await CloudSyncService.instance.syncNow();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(CloudSyncService.instance.lastSyncSummary)),
    );
  }

  Future<void> _clearLocalData() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('清除本地数据？'),
        content: const Text('待办、笔记和本地设置都会被删除，云端数据不会改变。此操作不可恢复。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('确认清除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final result = await DataManagerService.instance.clearAllData();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(result.message)));
  }

  Widget _card({required List<Widget> children}) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.only(top: 8, bottom: 16),
      children: [
        _card(children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.account_circle_outlined, color: Color(0xFF4A6CF7)),
            title: Text(AuthService.instance.email ?? '未登录',
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
            subtitle: const Text('账号与多设备同步', style: TextStyle(fontSize: 12)),
            onTap: () async {
              await Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => const LoginPage()));
              if (mounted) setState(() {});
            },
          ),
        ]),
        _card(children: [
          const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.widgets_outlined, color: Color(0xFF4A6CF7)),
            title: Text('待办小部件', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
            subtitle: Text('添加 Android 桌面小部件后可调整透明度', style: TextStyle(fontSize: 12)),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.add_to_home_screen, color: Color(0xFF4A6CF7)),
            title: const Text('添加到桌面', style: TextStyle(fontSize: 14)),
            onTap: () async {
              final supported = await TaskWidgetService.pinWidget();
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text(supported ? '请在系统提示中确认添加' : '当前桌面不支持应用内添加'),
              ));
            },
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                Text('透明度 ${_widgetAlpha.round()}%',
                    style: const TextStyle(fontSize: 13, color: Color(0xFF5A6072))),
                Expanded(
                  child: Slider(
                    value: _widgetAlpha,
                    min: 20,
                    max: 100,
                    divisions: 16,
                    activeColor: const Color(0xFF4A6CF7),
                    onChanged: (v) {
                      setState(() => _widgetAlpha = v);
                      TaskWidgetService.setAlpha(v.round());
                    },
                  ),
                ),
              ],
            ),
          ),
        ]),
        _card(children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.sync, color: Color(0xFF4A6CF7)),
            title: const Text('立即同步', style: TextStyle(fontSize: 14)),
            onTap: _sync,
          ),
        ]),
        _card(children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.delete_sweep_outlined, color: Colors.red),
            title: const Text('清除本地数据', style: TextStyle(fontSize: 14, color: Colors.red)),
            subtitle: const Text('删除本机待办、笔记和本地设置，不影响云端', style: TextStyle(fontSize: 12)),
            onTap: _clearLocalData,
          ),
        ]),
      ],
    );
  }
}
