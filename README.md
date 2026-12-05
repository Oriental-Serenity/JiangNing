# ApexFast

Windows 优先的桌面效率工具：`Ctrl + Space` 唤起一个输入框，把搜索、剪贴板、待办、笔记一次做完。Android 端共用同一套数据与云端同步。

A Windows-first desktop productivity tool. Hit `Ctrl + Space` and one input box covers search, clipboard, to-dos and notes. The Android build shares the same data and cloud sync.

[中文使用教程](#中文使用教程) · [English Guide](#english-guide)

## 界面预览 / Screenshots

> 截图待补充，图片放进 `docs/screenshots/` 即按下列文件名显示。
> Screenshots pending — drop images into `docs/screenshots/` with these names.

| 主界面 / Home | 剪贴板 / Clipboard |
| --- | --- |
| ![主界面](docs/screenshots/home.png) | ![剪贴板](docs/screenshots/clipboard.png) |

| 全局搜索 / Search | 待办任务 / Tasks |
| --- | --- |
| ![搜索](docs/screenshots/search.png) | ![待办](docs/screenshots/tasks.png) |

| 笔记 / Notes | 使用统计 / Usage |
| --- | --- |
| ![笔记](docs/screenshots/notes.png) | ![统计](docs/screenshots/usage.png) |

## 中文使用教程

### 1. 安装与启动

1. 从 [Releases](https://github.com/Oriental-Serenity/JiangNing/releases) 下载 `ApexFast-Setup-*.exe`，双击安装。
2. 系统需已安装 WebView2 运行时（Windows 11 自带，Windows 10 可能需手动装）。
3. 首次启动后程序常驻托盘。按 `Ctrl + Space` 唤出主窗口，再按一次或按 `Esc` 收起。

### 2. 全局搜索

1. 直接输入关键词，实时出结果，应用、文件与文件夹、系统命令、网页、笔记、设置项混排。
2. 中文可用拼音首字母，例如输入 `wx` 可匹配「微信」。
3. `↑` `↓` 在结果间移动，`Enter` 打开当前选中项（回车只用于打开，不会换行或触发其他提交）。
4. `Esc` 分三级生效：先清图片，再清文本，都为空时才隐藏窗口。
5. `Ctrl + V` 粘贴图片会进入图片预览行，可继续追加多张；右侧相机按钮可直接区域截屏。

### 3. 剪贴板历史

1. 复制任何文本、链接、图片或文件路径都会被自动记录，默认保留 200 条，上限可在设置里调整。
2. 顶部标签按「全部 / 文本 / 链接 / 图片 / 文件」筛选，标题行右侧搜索框按关键词过滤内容，两者可叠加。
3. 有新内容进入时列表自动滚回顶部；正在搜索时不打断当前结果。
4. 点击条目的行为由设置决定，三选一：仅复制、直接粘贴到上一个窗口、粘贴并同时复制。
5. 图片条目右侧可另存到系统下载目录；`×` 删除单条，右上角垃圾桶清空全部（不可恢复）。

### 4. 待办任务

1. 主窗口右侧进入「待办任务」。
2. 视图切换：全部、今日、3 天、7 天、已完成。
3. 点击 `+` 新建，可设分组、日期与重复规则；勾选即完成。
4. 支持批量操作：多选后统一改日期、改分组或删除。
5. Android 端可把待办放到桌面小组件，随时勾选。

### 5. 笔记

1. 「笔记备忘」按分组管理，支持颜色标记。
2. 点击进入编辑页，`Esc` 返回列表。
3. 笔记内容参与全局搜索，输入关键词可直接命中。

### 6. 定时休息与使用统计

1. 「定时休息」里设置工作间隔与休息时长，到点自动进入休息页并播放提示音。
2. 「使用记录」按天统计各应用使用时长，用条形图与占比展示。

### 7. 云同步与备份

1. 点击右上角头像登录账号。
2. 登录后自动同步待办、笔记、分组与删除记录，同步间隔可在设置中调整（5–30 分钟）。
3. 云端自动保留最近 30 个历史版本，可在设置中按版本恢复或删除。
4. 恢复前自动创建本地安全备份，失败时自动回滚；导入与恢复默认走智能去重，不会覆盖本地数据。

### 8. 从源码构建

环境：Flutter 3.x（Dart `^3.13.2`）、Visual Studio 2022（勾选「使用 C++ 的桌面开发」）。

```bash
flutter pub get
flutter run -d windows            # 开发调试
flutter build windows --release   # 产物：build\windows\x64\runner\Release\
```

生成安装包（需 Inno Setup 6）：

```powershell
.\build_installer.ps1
```

## English Guide

### 1. Install and launch

1. Download `ApexFast-Setup-*.exe` from [Releases](https://github.com/Oriental-Serenity/JiangNing/releases) and run the installer.
2. The WebView2 runtime is required (bundled with Windows 11; may need a manual install on Windows 10).
3. The app lives in the system tray. Press `Ctrl + Space` to show the window; press it again or hit `Esc` to hide.

### 2. Global search

1. Start typing — results appear instantly, mixing apps, files and folders, system commands, web results, notes and settings.
2. Chinese entries also match by pinyin initials, e.g. `wx` finds 微信 (WeChat).
3. Use `↑` `↓` to move between results; `Enter` opens the highlighted item. Enter is bound to opening only and never inserts a newline.
4. `Esc` works in three steps: clear pasted images, then clear text, and only hide the window when both are empty.
5. `Ctrl + V` with an image in the clipboard opens an image strip you can keep appending to; the camera button captures a region instead.

### 3. Clipboard history

1. Any copied text, link, image or file path is recorded automatically. 200 entries are kept by default; the limit is configurable in Settings.
2. Tabs filter by All / Text / Link / Image / File. The search box at the right of the header filters by keyword; both filters combine.
3. When new content arrives the list scrolls back to the top, without interrupting an active search.
4. Clicking an entry follows your setting: copy only, paste straight into the previous window, or paste and copy at the same time.
5. Image entries can be saved to the system Downloads folder. `×` deletes a single entry; the trash icon clears everything (not recoverable).

### 4. Tasks

1. Open **Tasks** from the right side of the main window.
2. Views: All, Today, 3 days, 7 days, Completed.
3. Click `+` to create a task with a group, due date and repeat rule; tick the checkbox to complete it.
4. Batch actions are supported: multi-select, then change date, group, or delete in one go.
5. On Android the same tasks run as a home-screen widget.

### 5. Notes

1. Notes are organized by group in the **Notes** panel, with color labels.
2. Click a note to edit; `Esc` returns to the list.
3. Note content is indexed by global search, so keywords jump straight to the note.

### 6. Break timer and usage stats

1. In **Break timer**, set the work interval and break length. The break page opens automatically with an alert sound.
2. **Usage** tracks per-app time by day, shown as bars and percentages.

### 7. Cloud sync and backup

1. Sign in with the avatar in the top right corner.
2. Tasks, notes, groups and deletions sync automatically. The interval (5–30 minutes) is configurable in Settings.
3. The last 30 cloud versions are retained and can be restored or deleted from Settings.
4. A local safety backup is created before every restore and rolled back on failure. Import and restore merge intelligently by default instead of overwriting local data.

### 8. Build from source

Requirements: Flutter 3.x (Dart `^3.13.2`), Visual Studio 2022 with the "Desktop development with C++" workload.

```bash
flutter pub get
flutter run -d windows            # debug run
flutter build windows --release   # output: build\windows\x64\runner\Release\
```

Build the installer (requires Inno Setup 6):

```powershell
.\build_installer.ps1
```

## 目录结构 / Project layout

```
lib/
  models/     data models
  pages/      pages and settings
  services/   search, clipboard, tasks, notes, sync
  theme/      theme and colors
  widgets/    panel-level components
supabase/     schema and incremental sync SQL
windows/      Windows runner and native icon extraction
```

## 致谢 / Credits

- 字体 / Font：小米 [MiSans](https://hyperos.mi.com/font)，遵循其字体许可协议，随应用分发，不得单独售卖。Distributed with the app under the MiSans license; the font may not be sold separately.
- 部分应用图标 / Some app icons：ZTools，许可见 / license in `assets/icons/LICENSE-ZTools.txt`.

## 许可证 / License

本项目采用 [MIT 许可证](LICENSE)，可自由使用、修改、分发与商用，保留版权声明即可。

Released under the [MIT License](LICENSE) — free to use, modify, distribute and sell, provided the copyright notice is kept.

字体与图标资源不受 MIT 覆盖，仍遵循各自原始许可。
Bundled fonts and icon assets are not covered by the MIT license and remain under their original terms.