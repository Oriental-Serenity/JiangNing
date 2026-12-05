import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_selector/file_selector.dart';
import 'package:window_manager/window_manager.dart';

import '../../services/clipboard_service.dart';
import '../../services/unified_search_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/image_action_button.dart';
import '../../widgets/region_screenshot.dart';

/// 图片操作 Mixin
/// 封装粘贴图片、截图、保存图片等逻辑，供 HomePage State 混入
mixin ImageActionsMixin<T extends StatefulWidget> on State<T> {
  // ==================== 状态 ====================

  final List<ui.Image> pastedImages = [];
  final List<Uint8List> pastedImageBytes = [];
  int selectedImageIndex = -1;
  bool isImagePreviewOpen = false;
  bool isCapturingScreenshot = false;
  bool isPickingDirectory = false;

  // ==================== 子类需实现 ====================

  TextEditingController get searchController;
  FocusNode get searchFocusNode;

  // ==================== 图片操作区 UI ====================

  Widget buildImageSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '选择操作',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              ImageActionButton(icon: Icons.save_alt, label: '全部保存', color: AppTheme.accentBlue, onTap: saveAllImages),
              const SizedBox(width: 16),
              ImageActionButton(icon: Icons.folder_open, label: '保存到', color: AppTheme.accentPurple, onTap: saveImagesToSelectedDirectory),
              const SizedBox(width: 16),
              ImageActionButton(icon: Icons.content_copy, label: '保存并转路径', color: AppTheme.accentOrange, onTap: saveImagesAndCopyPaths),
              const SizedBox(width: 16),
              ImageActionButton(icon: Icons.delete_sweep, label: '全部清除', color: const Color(0xFFEF476F), onTap: clearAllImages),
            ],
          ),
        ],
      ),
    );
  }

  // ==================== 粘贴 / 截图 ====================

  void handleImagePasted(ui.Image image) async {
    final bytes = await ClipboardService.instance.encodePng(image);
    if (bytes == null) {
      image.dispose();
      return;
    }
    if (!mounted) {
      image.dispose();
      return;
    }
    searchController.clear();
    UnifiedSearchService.instance.clear();
    setState(() {
      pastedImages.add(image);
      pastedImageBytes.add(bytes);
      selectedImageIndex = pastedImages.length - 1;
    });
  }

  Future<void> handleScreenshot() async {
    if (isCapturingScreenshot) return;

    ui.Image? fullScreen;
    isCapturingScreenshot = true;
    try {
      await windowManager.hide();
      await Future.delayed(const Duration(milliseconds: 300));

      fullScreen = await ClipboardService.instance.captureScreen();
      if (fullScreen == null) {
        await windowManager.show();
        return;
      }

      if (!mounted) return;
      final selection = Navigator.of(context).push<ui.Image?>(
        PageRouteBuilder(
          opaque: false,
          pageBuilder: (context, animation, secondaryAnimation) =>
              RegionScreenshot(fullScreen: fullScreen!, onComplete: (image) => Navigator.of(context).pop(image)),
        ),
      );

      await windowManager.show();
      await windowManager.focus();
      final cropped = await selection;
      if (cropped == null) return;

      final bytes = await ClipboardService.instance.encodePng(cropped);
      if (bytes == null) {
        cropped.dispose();
        return;
      }
      if (!mounted) {
        cropped.dispose();
        return;
      }
      final copied = await ClipboardService.instance.copyImage(cropped);
      if (!mounted) {
        cropped.dispose();
        return;
      }
      searchController.clear();
      UnifiedSearchService.instance.clear();
      setState(() {
        pastedImages.add(cropped);
        pastedImageBytes.add(bytes);
        selectedImageIndex = pastedImages.length - 1;
      });
      showSnackBar(copied ? '截图已复制到剪贴板' : '截图完成，复制到剪贴板失败');
    } catch (_) {
      await windowManager.show();
    } finally {
      fullScreen?.dispose();
      isCapturingScreenshot = false;
    }
  }

  // ==================== 图片管理 ====================

  void removeImage(int index) {
    final removesLastImage = pastedImages.length == 1;
    setState(() {
      pastedImages[index].dispose();
      pastedImages.removeAt(index);
      pastedImageBytes.removeAt(index);
      if (pastedImages.isEmpty) {
        selectedImageIndex = -1;
      } else if (selectedImageIndex >= pastedImages.length) {
        selectedImageIndex = pastedImages.length - 1;
      }
    });
    if (removesLastImage) focusSearchInput();
  }

  void clearAllImages() {
    final hadImages = pastedImages.isNotEmpty;
    setState(() {
      for (final img in pastedImages) {
        img.dispose();
      }
      pastedImages.clear();
      pastedImageBytes.clear();
      selectedImageIndex = -1;
    });
    if (hadImages) focusSearchInput();
  }

  void focusSearchInput() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) searchFocusNode.requestFocus();
    });
  }

  Future<void> openSelectedImage() async {
    if (isImagePreviewOpen || selectedImageIndex < 0 || selectedImageIndex >= pastedImageBytes.length) {
      return;
    }
    isImagePreviewOpen = true;
    final imageBytes = pastedImageBytes[selectedImageIndex];
    await showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.all(36),
        child: GestureDetector(
          onTap: () => Navigator.of(context).pop(),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.memory(imageBytes, fit: BoxFit.contain),
          ),
        ),
      ),
    );
    isImagePreviewOpen = false;
  }

  // ==================== 图片保存 ====================

  Future<void> saveAllImages() async {
    final downloadPath = _downloadPath;
    if (downloadPath == null) return;
    final paths = await ClipboardService.instance.saveImagesToDirectory(pastedImages, downloadPath);
    _showSaveResult(paths, downloadPath);
  }

  Future<void> saveImagesToSelectedDirectory() async {
    isPickingDirectory = true;
    try {
      final directoryPath = await getDirectoryPath(confirmButtonText: '保存到此文件夹');
      if (directoryPath == null) return;
      final paths = await ClipboardService.instance.saveImagesToDirectory(pastedImages, directoryPath);
      _showSaveResult(paths, directoryPath);
    } finally {
      isPickingDirectory = false;
    }
  }

  Future<void> saveImagesAndCopyPaths() async {
    final downloadPath = _downloadPath;
    if (downloadPath == null) return;
    final paths = await ClipboardService.instance.saveImagesToDirectory(pastedImages, downloadPath);
    if (paths.isEmpty) {
      showSnackBar('保存失败');
      return;
    }
    await Clipboard.setData(ClipboardData(text: paths.join('\n')));
    showSnackBar('已保存 ${paths.length} 张到 $downloadPath，并复制路径');
  }

  String? get _downloadPath {
    final userProfile = Platform.environment['USERPROFILE'];
    if (userProfile == null) {
      showSnackBar('无法获取下载目录');
      return null;
    }
    return '$userProfile\\Downloads';
  }

  void _showSaveResult(List<String> paths, String directoryPath) {
    if (paths.isEmpty) {
      showSnackBar('保存失败：$directoryPath');
      return;
    }
    if (paths.length == 1 && pastedImages.length == 1) {
      showSnackBar('已保存到 ${paths.first}');
      return;
    }
    final count = '${paths.length}/${pastedImages.length}';
    showSnackBar('已保存 $count 张到 $directoryPath');
  }

  void showSnackBar(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(seconds: 2), behavior: SnackBarBehavior.floating),
    );
  }

  /// 释放图片资源
  void disposeImages() {
    for (final img in pastedImages) {
      img.dispose();
    }
    pastedImages.clear();
    pastedImageBytes.clear();
  }
}
