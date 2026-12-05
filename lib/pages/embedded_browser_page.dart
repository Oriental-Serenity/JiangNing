import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_windows/webview_windows.dart';

class EmbeddedBrowserPage extends StatefulWidget {
  final String initialUrl;

  const EmbeddedBrowserPage({super.key, required this.initialUrl});

  @override
  State<EmbeddedBrowserPage> createState() => _EmbeddedBrowserPageState();
}

class _EmbeddedBrowserPageState extends State<EmbeddedBrowserPage> {
  final _controller = WebviewController();
  final _addressController = TextEditingController();
  bool _ready = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      await _controller.initialize();
      await _controller.setBackgroundColor(Colors.white);
      await _controller.loadUrl(widget.initialUrl);
      _addressController.text = widget.initialUrl;
      if (mounted) setState(() => _ready = true);
    } catch (error) {
      if (mounted) setState(() => _error = '内置浏览器初始化失败：$error');
    }
  }

  Future<void> _loadAddress() async {
    final value = _addressController.text.trim();
    if (value.isEmpty) return;
    final url = value.startsWith('http://') || value.startsWith('https://')
        ? value
        : 'https://$value';
    await _controller.loadUrl(url);
    _addressController.text = url;
  }

  @override
  void dispose() {
    _addressController.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        SingleActivator(LogicalKeyboardKey.escape):
            () => Navigator.of(context).pop(),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: const Color(0xFFF4F6FA),
          appBar: AppBar(
            toolbarHeight: 58,
            elevation: 0,
            backgroundColor: const Color(0xFFF4F6FA),
            surfaceTintColor: Colors.transparent,
            titleSpacing: 8,
            leading: Padding(
              padding: const EdgeInsets.only(left: 8),
              child: IconButton(
                tooltip: '关闭',
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
            title: Row(
              children: [
            IconButton(
              tooltip: '后退',
              icon: const Icon(Icons.arrow_back),
              onPressed: _ready ? _controller.goBack : null,
            ),
            IconButton(
              tooltip: '前进',
              icon: const Icon(Icons.arrow_forward),
              onPressed: _ready ? _controller.goForward : null,
            ),
            IconButton(
              tooltip: '主页',
              icon: const Icon(Icons.home_outlined),
              onPressed: _ready
                  ? () => _controller.loadUrl(widget.initialUrl)
                  : null,
            ),
            Expanded(
              child: Container(
                height: 38,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 8,
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    const Icon(Icons.lock_outline, size: 16, color: Color(0xFF7E8A9A)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _addressController,
                        onSubmitted: (_) => _loadAddress(),
                        decoration: const InputDecoration(
                          hintText: '输入网址',
                          isDense: true,
                          border: InputBorder.none,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            IconButton(
              tooltip: '刷新',
              icon: const Icon(Icons.refresh),
              onPressed: _ready ? _controller.reload : null,
            ),
              ],
            ),
          ),
          body: _error != null
              ? Center(child: Text(_error!))
              : !_ready
                  ? const Center(child: CircularProgressIndicator())
                  : Webview(_controller),
        ),
      ),
    );
  }
}
