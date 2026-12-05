import 'dart:async';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:win32/win32.dart';

/// 休息开始/结束提示音，仅在 Windows 上播放。
class RestBreakSoundService {
  RestBreakSoundService._();

  static final RestBreakSoundService instance = RestBreakSoundService._();
  String? _soundPath;

  Future<void> init() async {
    if (!Platform.isWindows || _soundPath != null) return;
    try {
      final data = await rootBundle.load('assets/sounds/rest_break.wav');
      final directory = await getTemporaryDirectory();
      _soundPath =
          '${directory.path}${Platform.pathSeparator}apexfast_rest_break.wav';
      await File(_soundPath!).writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        flush: true,
      );
    } catch (error) {
      _soundPath = null;
      print('休息提示音预加载失败: $error');
    }
  }

  void play() {
    if (!Platform.isWindows) return;
    try {
      final path = _soundPath;
      if (path == null) return;
      final nativePath = path.toNativeUtf16();
      PlaySound(nativePath, 0, SND_FILENAME | SND_ASYNC);
      calloc.free(nativePath);
    } catch (error) {
      print('休息提示音播放失败: $error');
    }
  }
}
