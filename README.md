# ApexFast

一款 Windows 优先的桌面效率工具，用 `Ctrl + Space` 唤起一个输入框，完成搜索、剪贴板、待办、笔记这些高频操作，Android 端共用同一套数据与云端同步。

## 功能

- **全局搜索**：应用、文件、文件夹、系统命令、网页、笔记统一检索，支持拼音首字母，回车直接打开当前选中项。
- **剪贴板历史**：自动记录文本 / 链接 / 图片 / 文件路径，按类型筛选、关键词搜索、新内容自动回到顶部，点击即复制或直接粘贴到前台窗口。
- **待办任务**：分组、日期视图、重复规则、批量操作，Android 端提供桌面小组件。
- **笔记**：分组管理、颜色标记、全文搜索，内置编辑页。
- **使用时长统计**：记录各应用使用情况并可视化。
- **定时休息**：按间隔提醒并进入休息页，支持自定义时长与提示音。
- **云端同步与备份**：基于 Supabase 的账号体系，多设备增量同步，自动保留历史版本并支持按版本恢复。

## 界面预览

> 截图待补充。把图片放进 `docs/screenshots/`，按下表命名即可显示。

| 主界面 | 剪贴板历史 |
| --- | --- |
| ![主界面](docs/screenshots/home.png) | ![剪贴板](docs/screenshots/clipboard.png) |

| 全局搜索 | 待办任务 |
| --- | --- |
| ![搜索](docs/screenshots/search.png) | ![待办](docs/screenshots/tasks.png) |

| 笔记 | 使用统计 |
| --- | --- |
| ![笔记](docs/screenshots/notes.png) | ![统计](docs/screenshots/usage.png) |

## 环境要求

- Flutter 3.x（Dart SDK `^3.13.2`）
- Windows 10/11，需安装 WebView2 运行时
- Visual Studio 2022，勾选「使用 C++ 的桌面开发」

## 构建

```bash
flutter pub get
flutter run -d windows            # 开发调试
flutter build windows --release   # 产物在 build\windows\x64\runner\Release\
```

生成安装包（需要 Inno Setup 6）：

```powershell
.\build_installer.ps1
```

## 目录结构

```
lib/
  models/     数据模型
  pages/      页面与设置页
  services/   搜索、剪贴板、任务、笔记、同步等业务服务
  theme/      主题与配色
  widgets/    面板级组件
supabase/     数据库结构与增量同步 SQL
windows/      Windows runner 与原生图标提取
```

## 致谢

- 字体：小米 [MiSans](https://hyperos.mi.com/font)，遵循其字体许可协议，随应用分发，不得单独售卖。
- 部分应用图标资源来自 ZTools，许可见 `assets/icons/LICENSE-ZTools.txt`。

## 许可证

尚未指定开源许可证，默认保留所有权利。如需他人复用，请先补充 `LICENSE` 文件。