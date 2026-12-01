import '../models/user.dart';
import 'package:image_picker/image_picker.dart';
import 'api_exception.dart';
import 'api_client.dart';
import 'social_sign_in.dart';

class AuthService {
  AuthService({ApiClient? api}) : _api = api ?? ApiClient();

  final ApiClient _api;

  /// معرّف طلب التسجيل المعلّق (يعيده الخادم مع إرسال الرمز ويُرسل مع تأكيده):
  /// من يسجّل بنفس الرقم لا يستبدل بيانات صاحبه.
  String? _registrationId;

  /// رسالة من السيرفر عند آخر دخول (مثل: أُعيد تفعيل حسابك / أُلغي طلب الحذف).
  String? lastLoginNotice;

  /// إنشاء الحساب للعملاء فقط؛ رمز/رابط دعوة من الإدارة يجعله بائعاً أو موظفاً.
  Future<void> register({
    String? invitationToken,
    required String firstName,
    required String lastName,
    required String phone,
    String? address,
    required String email,
    required String password,
    required String passwordConfirmation,
    String? storeName,
    String? referralCode,
  }) async {
    final data = await _api.post(
      '/auth/register',
      withAuth: false,
      body: {
        if (invitationToken != null && invitationToken.isNotEmpty)
          'invitation_token': invitationToken,
        'first_name': firstName,
        'last_name': lastName,
        'phone': phone,
        'address': address,
        'email': email,
        'password': password,
        'password_confirmation': passwordConfirmation,
        if (storeName != null) 'store_name': storeName,
        if (referralCode != null && referralCode.isNotEmpty)
          'referral_code': referralCode,
      },
    );
    _registrationId =
        data is Map ? data['registration_id']?.toString() : null;
  }

  Future<AppUser?> verifyRegistration({
    required String phone,
    required String code,
    XFile? identityDocument,
  }) async {
    final fields = {
      if (_registrationId != null) 'registration_id': _registrationId!,
      'phone': phone,
      'code': code,
    };
    final data = identityDocument == null
        ? await _api.post(
            '/auth/register/verify',
            withAuth: false,
            body: fields,
          )
        : await _api.postMultipartNoAuth(
            '/auth/register/verify',
            fields: fields,
            files: {'identity_document': identityDocument},
          );

    if (data['pending_approval'] == true) return null;

    await _api.saveToken(data['token']);
    return AppUser.fromJson(data['user']);
  }

  Future<AppUser> login({
    required String identifier,
    required String password,
  }) async {
    final data = await _api.post(
      '/auth/login',
      withAuth: false,
      body: {'identifier': identifier, 'password': password},
    );

    return _finishLogin(data);
  }

  /// [provider]: google | facebook. [token]: رمز المزوّد كما أعطاه للتطبيق.
  Future<AppUser> socialLogin({
    required String provider,
    required String token,
  }) async {
    final data = await _api.post(
      '/auth/social/$provider',
      withAuth: false,
      body: {'token': token},
    );
    return _finishLogin(data);
  }

  /// الخطوة الثانية: الرمز من تطبيق المصادقة (أو رمز استرداد).
  Future<AppUser> completeTwoFactor({
    required String challenge,
    required String code,
  }) async {
    final data = await _api.post(
      '/auth/two-factor',
      withAuth: false,
      body: {'challenge': challenge, 'code': code},
    );
    return _finishLogin(data);
  }

  Future<AppUser> _finishLogin(dynamic data) async {
    if (data is Map && data['two_factor_required'] == true) {
      throw TwoFactorRequired(
        '${data['challenge']}',
        '${data['message'] ?? ''}',
      );
    }
    await _api.saveToken(data['token']);
    final notice = data is Map ? data['notice'] : null;
    lastLoginNotice = notice is String && notice.isNotEmpty ? notice : null;
    try {
      final user = await currentUser();
      if (user == null) {
        throw const ApiException('تعذّر تحميل بيانات الحساب بعد تسجيل الدخول.');
      }
      return user;
    } catch (_) {
      await _api.clearToken();
      rethrow;
    }
  }

  Future<void> requestPasswordReset({required String identifier}) async {
    await _api.post(
      '/auth/forgot-password',
      withAuth: false,
      body: {'identifier': identifier},
    );
  }

  Future<void> resetPassword({
    required String identifier,
    required String code,
    required String password,
    required String passwordConfirmation,
  }) async {
    await _api.post(
      '/auth/reset-password',
      withAuth: false,
      body: {
        'identifier': identifier,
        'code': code,
        'password': password,
        'password_confirmation': passwordConfirmation,
      },
    );
  }

  /// يمسح التوكن محلياً دائماً؛ فشل طلب الخروج على السيرفر (توكن منتهٍ مثلاً) لا يمنعه.
  Future<void> logout() async {
    try {
      await SocialSignIn.signOutProviders();
      await _api.post('/auth/logout');
    } catch (_) {
      // التوكن منتهٍ أو لا اتصال: الجلسة على السيرفر ستنتهي وحدها
    } finally {
      await _api.clearToken();
    }
  }

  /// السيرفر أنهى الجلسة بنفسه (إيقاف/حذف الحساب): نمسح التوكن محلياً فقط.
  Future<void> clearLocalSession() => _api.clearToken();

  Future<AppUser?> currentUser() async {
    final t = await _api.token;
    if (t == null) return null;

    try {
      final data = await _api.get('/auth/me');
      return AppUser.fromJson(data['data'] ?? data);
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        await _api.clearToken();
      }
      rethrow;
    }
  }
}
