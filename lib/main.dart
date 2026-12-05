import 'dart:io';

import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';
import 'package:screen_retriever/screen_retriever.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'theme/app_theme.dart';
import 'pages/home_page.dart';
import 'navigator_key.dart';
import 'services/tray_service.dart';
import 'services/theme_service.dart';
import 'services/app_settings_service.dart';
import 'services/startup_service.dart';
import 'services/search_settings_service.dart';
import 'services/custom_folder_service.dart';
import 'services/background_timer_service.dart';
import 'services/exercise_reminder_service.dart';
import 'services/json_repo.dart';
import 'services/task_service.dart';
import 'services/dashboard_settings_service.dart';
import 'services/app_usage_service.dart';
import 'services/rest_break_session.dart';
import 'services/rest_break_sound_service.dart';
import 'services/window_focus_helper.dart';
import 'services/cloud_sync_service.dart';
import 'pages/login_page.dart';
import 'pages/mobile_shell_page.dart';

/// 应用入口（Windows 桌面端）。
void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Windows Run 注册项会附带此参数。开机启动时保持窗口隐藏，
  // 仅通过托盘和全局快捷键提供入口；手动启动仍显示主窗口。
  final isStartupLaunch = Platform.executableArguments.contains(
    StartupService.startupArgument,
  );
  final isMobile = Platform.isAndroid || Platform.isIOS;

  // 初始化主题服务（需在 runApp 前）
  await ThemeService.instance.init();
  await RestBreakSoundService.instance.init();

  // 初始化应用设置服务
  await AppSettingsService.instance.init();
  await SearchSettingsService.instance.init();
  await CustomFolderService.instance.init();
  if (!isMobile) {
    AppSettingsService.instance.toggleWindowCallback = _toggleWindowVisibility;
    await AppSettingsService.instance.registerToggleHotKey();
  }

  // 启动后台统一计时器
  BackgroundTimerService.instance.start();

  // 初始化效率工具服务
  await ExerciseReminderService.instance.init();
  await JsonRepo.instance.init();
  await TaskService.instance.init();
  await DashboardSettingsService.instance.init();
  await AppUsageService.instance.init();

  // 初始化 Supabase
  await Supabase.initialize(
    url: 'https://kfklrblqljhmcphrerai.supabase.co',
    anonKey: 'sb_publishable_G6fMe1b4JuU242cNF8KXxw_ok1dpy1B',
  );

  LoginPage.afterLoginHook = CloudSyncService.instance.syncAfterLogin;

  // 启动本地优先云同步：断网继续使用本地 JSON，联网后自动推送和拉取。
  await CloudSyncService.instance.start();

  if (isMobile) {
    ThemeService.instance.setMobileLightMode(true);
    runApp(const ApexFastMobileApp());
    return;
  }

  await windowManager.ensureInitialized();

  final primaryDisplay = await screenRetriever.getPrimaryDisplay();
  final screenSize = primaryDisplay.size;
  final windowWidth = screenSize.width * 0.75;
  final windowHeight = screenSize.height * 0.75;

  final windowOptions = WindowOptions(
    size: Size(windowWidth, windowHeight),
    minimumSize: const Size(800, 560),
    center: true,
    backgroundColor: Colors.transparent,
    skipTaskbar: true,
    titleBarStyle: TitleBarStyle.hidden,
  );

  await windowManager.waitUntilReadyToShow(windowOptions, () async {
    if (!isStartupLaunch) {
      await windowManager.show();
      await windowManager.focus();
    }
  });

  // 初始化系统托盘
  if (AppSettingsService.instance.showTray) {
    await TrayService.instance.init();
  }

  runApp(const ApexFastApp());
}

Future<void> _toggleWindowVisibility() async {
  if (RestBreakSession.instance.isActive ||
      ExerciseReminderService.instance.breakWindowOpen) {
    return;
  }
  final visible = await windowManager.isVisible();
  if (visible) {
    await windowManager.hide();
  } else {
    await showAndFocusWindow();
    // 窗口激活后主动把焦点交回搜索框，避免因焦点事件时序导致键盘失效
    HomePage.requestSearchFocus();
  }
}

class ApexFastApp extends StatelessWidget {
  const ApexFastApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ThemeService.instance,
      builder: (context, _) {
        final mode = ThemeService.instance.mode;
        return MaterialApp(
          title: 'ApexFast',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: mapThemeMode(mode),
          navigatorKey: appNavigatorKey,
          home: const HomePage(),
        );
      },
    );
  }
}

class ApexFastMobileApp extends StatelessWidget {
  const ApexFastMobileApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ApexFast',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: const MobileShellPage(),
    );
  }
}

/// 主题模式映射
ThemeMode mapThemeMode(ThemeModeOption mode) {
  switch (mode) {
    case ThemeModeOption.light:
      return ThemeMode.light;
    case ThemeModeOption.dark:
      return ThemeMode.dark;
    case ThemeModeOption.system:
      return ThemeMode.system;
  }
}
