import 'package:supabase_flutter/supabase_flutter.dart';

/// 用户认证服务 - 邮箱验证码（OTP）模式，注册登录合二为一
class AuthService {
  AuthService._internal();
  static final AuthService instance = AuthService._internal();

  SupabaseClient get _client => Supabase.instance.client;
  User? get currentUser => _client.auth.currentUser;
  bool get isLoggedIn => currentUser != null;
  String? get userId => currentUser?.id;
  String? get email => currentUser?.email;

  /// 认证状态变化流
  Stream<AuthState> get authState => _client.auth.onAuthStateChange;

  /// 发送邮箱验证码（新用户自动注册，老用户直接登录）
  Future<void> sendOTP(String email) async {
    await _client.auth.signInWithOtp(
      email: email.trim(),
      shouldCreateUser: true,
    );
  }

  /// 验证邮箱验证码并登录
  Future<AuthResponse> verifyOTP({
    required String email,
    required String code,
  }) async {
    return _client.auth.verifyOTP(
      email: email.trim(),
      token: code.trim(),
      type: OtpType.email,
    );
  }

  /// 登出
  Future<void> signOut() async {
    await _client.auth.signOut();
  }

  /// 获取当前用户资料
  Future<Map<String, dynamic>?> getProfile() async {
    if (!isLoggedIn) return null;
    final res = await _client
        .from('profiles')
        .select()
        .eq('id', userId!)
        .maybeSingle();
    return res;
  }

  /// 更新用户资料
  Future<void> updateProfile({
    String? username,
    String? avatarUrl,
  }) async {
    if (!isLoggedIn) return;
    final updates = <String, dynamic>{
      'updated_at': DateTime.now().toIso8601String(),
    };
    if (username != null) updates['username'] = username;
    if (avatarUrl != null) updates['avatar_url'] = avatarUrl;
    await _client.from('profiles').update(updates).eq('id', userId!);
  }
}
