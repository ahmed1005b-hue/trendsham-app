import 'package:flutter_test/flutter_test.dart';
import 'package:trendsham/services/api_client.dart';
import 'package:trendsham/services/auth_service.dart';

/// يسجّل ما يُرسل للخادم بدل الشبكة.
class _FakeApiClient extends ApiClient {
  final posts = <String, Map<String, dynamic>?>{};

  @override
  Future<dynamic> post(String path,
      {Map<String, dynamic>? body,
      bool withAuth = true,
      Map<String, String>? headers}) async {
    posts[path] = body;
    if (path == '/auth/register') {
      return {'message': 'تم إرسال رمز التحقق.', 'registration_id': 'reg-42'};
    }
    return {'pending_approval': true};
  }
}

void main() {
  test('verification sends back the registration id the server returned',
      () async {
    final api = _FakeApiClient();
    final auth = AuthService(api: api);

    await auth.register(
      firstName: 'سارة',
      lastName: 'أحمد',
      phone: '0933000000',
      email: 'sara@example.com',
      password: 'Password123!',
      passwordConfirmation: 'Password123!',
    );
    await auth.verifyRegistration(phone: '0933000000', code: '123456');

    expect(api.posts['/auth/register/verify'], {
      'registration_id': 'reg-42',
      'phone': '0933000000',
      'code': '123456',
    });
  });
}
