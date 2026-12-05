import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';
import '../theme/app_colors.dart';
import '../services/theme_service.dart';
import '../services/auth_service.dart';

/// 登录页 - 邮箱验证码模式
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  /// 登录成功后的同步钩子，由各端入口注入：
  /// 桌面端注入 CloudSyncService.pullAfterLogin，移动端注入 MobileSyncService.pullAfterLogin。
  static Future<void> Function()? afterLoginHook;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _emailController = TextEditingController();
  final _codeControllers = List.generate(6, (_) => TextEditingController());
  final _codeFocusNodes = List.generate(6, (_) => FocusNode());

  bool _codeSent = false;
  bool _loading = false;
  bool _verifying = false;
  String? _error;
  int _countdown = 0;
  Timer? _timer;

  /// 常用邮箱后缀
  static const List<String> _emailSuffixes = [
    '@qq.com',
    '@163.com',
    '@126.com',
    '@gmail.com',
    '@outlook.com',
    '@foxmail.com',
  ];

  /// 是否显示邮箱后缀快捷补全（输入了前缀且不含 @ 时显示）
  bool get _showEmailSuffixes {
    final text = _emailController.text.trim();
    return text.isNotEmpty && !text.contains('@');
  }

  @override
  void dispose() {
    _emailController.dispose();
    for (final c in _codeControllers) {
      c.dispose();
    }
    for (final f in _codeFocusNodes) {
      f.dispose();
    }
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _sendCode() async {
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      setState(() => _error = '请输入邮箱');
      return;
    }
    if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(email)) {
      setState(() => _error = '邮箱格式不正确');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await AuthService.instance.sendOTP(email);
      setState(() {
        _codeSent = true;
        _countdown = 60;
      });
      _startCountdown();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _codeFocusNodes[0].requestFocus();
      });
    } on AuthException catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = '发送失败，请检查网络或邮箱配置');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _startCountdown() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_countdown <= 0) {
        timer.cancel();
      } else {
        setState(() => _countdown--);
      }
    });
  }

  Future<void> _verifyCode() async {
    final code = _codeControllers.map((c) => c.text).join();
    if (code.length != 6) {
      setState(() => _error = '请输入6位验证码');
      return;
    }

    setState(() {
      _verifying = true;
      _error = null;
    });

    try {
      await AuthService.instance.verifyOTP(
        email: _emailController.text.trim(),
        code: code,
      );
      // 登录后执行各端注入的同步钩子（智能恢复 + 备份云端）。
      final hook = LoginPage.afterLoginHook;
      if (hook != null) await hook();
      if (mounted) Navigator.of(context).pop(true);
    } on AuthException catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = '验证失败，请检查验证码');
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  void _onCodeChanged(int index, String value) {
    if (value.length == 1 && index < 5) {
      _codeFocusNodes[index + 1].requestFocus();
    }
    if (value.isEmpty && index > 0) {
      _codeFocusNodes[index - 1].requestFocus();
    }
    if (value.length == 1 && index == 5) {
      final code = _codeControllers.map((c) => c.text).join();
      if (code.length == 6) {
        _verifyCode();
      }
    }
  }

  void _backToEmail() {
    setState(() {
      _codeSent = false;
      _error = null;
    });
    for (final c in _codeControllers) {
      c.clear();
    }
  }

  /// 渐变按钮（蓝色渐变背景 + 白色文字 + 发光阴影）
  Widget _buildGradientButton({
    required VoidCallback? onPressed,
    required bool loading,
    required String label,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF6C8EFF), Color(0xFF4A6CF7)],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF4A6CF7).withValues(alpha: 0.35),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(14),
            splashColor: Colors.transparent,
            highlightColor: Colors.transparent,
            child: Center(
              child: loading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      label,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ThemeService.instance,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: AppColors.pageBg,
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 24,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 380),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 32,
                      vertical: 36,
                    ),
                    decoration: BoxDecoration(
                color: AppColors.cardBg,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 40,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 返回按钮
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: Container(
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.arrow_back,
                        size: 22,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Logo + 标题
                  Center(
                    child: Column(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Image.asset(
                            'assets/app_icon.png',
                            width: 56,
                            height: 56,
                            fit: BoxFit.cover,
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          'ApexFast',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _codeSent ? '验证码已发送至邮箱' : '输入邮箱获取验证码，未注册自动创建账号',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),

                  // 邮箱输入
                  if (!_codeSent) ...[
                    TextField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      style: const TextStyle(fontSize: 15),
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: '邮箱地址',
                        hintStyle: TextStyle(
                          color: AppTheme.textHint,
                          fontSize: 14,
                        ),
                        prefixIcon: Icon(
                          Icons.alternate_email,
                          size: 20,
                          color: AppTheme.textSecondary,
                        ),
                        filled: true,
                        fillColor: AppColors.inputBg,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 16,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    if (_showEmailSuffixes) ...[
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _emailSuffixes.map((suffix) {
                          return GestureDetector(
                            onTap: () {
                              final prefix = _emailController.text.trim();
                              setState(() {
                                _emailController.text = prefix + suffix;
                                _emailController.selection =
                                    TextSelection.fromPosition(
                                      TextPosition(
                                        offset: _emailController.text.length,
                                      ),
                                    );
                              });
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF0F4FF),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                suffix,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.accentBlue,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                    const SizedBox(height: 16),
                    _buildGradientButton(
                      onPressed: _loading ? null : _sendCode,
                      loading: _loading,
                      label: '获取验证码',
                    ),
                  ] else ...[
                    // 验证码输入
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: List.generate(6, (index) {
                        return SizedBox(
                          width: 44,
                          height: 52,
                          child: TextField(
                            controller: _codeControllers[index],
                            focusNode: _codeFocusNodes[index],
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                            ),
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(1),
                            ],
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: AppColors.inputBg,
                              contentPadding: EdgeInsets.zero,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide.none,
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(
                                  color: AppTheme.accentBlue,
                                  width: 2,
                                ),
                              ),
                            ),
                            onChanged: (v) => _onCodeChanged(index, v),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 20),
                    _buildGradientButton(
                      onPressed: _verifying ? null : _verifyCode,
                      loading: _verifying,
                      label: '登录',
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        GestureDetector(
                          onTap: _backToEmail,
                          child: Text(
                            '更换邮箱',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppTheme.textSecondary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        GestureDetector(
                          onTap: _countdown == 0 ? _sendCode : null,
                          child: Text(
                            _countdown > 0 ? '$_countdown 秒后重发' : '重新发送',
                            style: TextStyle(
                              fontSize: 13,
                              color: _countdown > 0
                                  ? AppTheme.textHint
                                  : AppTheme.accentBlue,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],

                  // 错误提示
                  if (_error != null) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF0F0),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.error_outline,
                            size: 16,
                            color: Colors.red,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              _error!,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.red,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 20),
                  Center(
                    child: Text(
                      '新用户验证后自动注册并登录',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: Text(
                      '登录即代表同意用户协议和隐私政策',
                      style: TextStyle(fontSize: 11, color: AppTheme.textHint),
                    ),
                  ),
                ],
                ),
              ),
            ),
          ),
        ),
        ),
        );
      },
    );
  }
}
