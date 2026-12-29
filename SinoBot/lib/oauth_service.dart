import 'package:flutter_appauth/flutter_appauth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SinoOAuth {
  SinoOAuth({FlutterAppAuth? appAuth, FlutterSecureStorage? storage})
      : _appAuth = appAuth ?? const FlutterAppAuth(),
        _storage = storage ?? const FlutterSecureStorage();

  final FlutterAppAuth _appAuth;
  final FlutterSecureStorage _storage;

  static const redirectUri = 'com.luqbr.sinobot://oauthredirect';
  static const googleClientId = String.fromEnvironment('GOOGLE_OAUTH_CLIENT_ID');
  static const githubClientId = String.fromEnvironment('GITHUB_OAUTH_CLIENT_ID');

  Future<bool> connectGoogle() async {
    if (googleClientId.isEmpty) {
      throw Exception('Google OAuth is not configured. Build with GOOGLE_OAUTH_CLIENT_ID from your Google Cloud OAuth client.');
    }
    final result = await _appAuth.authorizeAndExchangeCode(
      AuthorizationTokenRequest(
        googleClientId,
        redirectUri,
        serviceConfiguration: const AuthorizationServiceConfiguration(
          authorizationEndpoint: 'https://accounts.google.com/o/oauth2/v2/auth',
          tokenEndpoint: 'https://oauth2.googleapis.com/token',
        ),
        scopes: const [
          'openid', 'email', 'profile',
          'https://www.googleapis.com/auth/gmail.readonly',
          'https://www.googleapis.com/auth/gmail.send',
          'https://www.googleapis.com/auth/calendar.events',
        ],
        additionalParameters: const {
          'access_type': 'offline',
          'prompt': 'consent',
        },
      ),
    );
    final token = result?.accessToken;
    if (token == null || token.isEmpty) return false;
    await _storage.write(key: 'oauth.google.access', value: token);
    if (result?.refreshToken != null) {
      await _storage.write(key: 'oauth.google.refresh', value: result!.refreshToken);
    }
    if (result?.accessTokenExpirationDateTime != null) {
      await _storage.write(key: 'oauth.google.expiry', value: result!.accessTokenExpirationDateTime!.toIso8601String());
    }
    return true;
  }

  Future<bool> connectGitHub() async {
    if (githubClientId.isEmpty) {
      throw Exception('GitHub OAuth is not configured. Build with GITHUB_OAUTH_CLIENT_ID from your GitHub OAuth App.');
    }
    final result = await _appAuth.authorizeAndExchangeCode(
      AuthorizationTokenRequest(
        githubClientId,
        redirectUri,
        serviceConfiguration: const AuthorizationServiceConfiguration(
          authorizationEndpoint: 'https://github.com/login/oauth/authorize',
          tokenEndpoint: 'https://github.com/login/oauth/access_token',
        ),
        scopes: const ['read:user', 'user:email', 'repo'],
      ),
    );
    final token = result?.accessToken;
    if (token == null || token.isEmpty) return false;
    await _storage.write(key: 'oauth.github.access', value: token);
    return true;
  }

  Future<String?> token(String provider) async =>
      _storage.read(key: 'oauth.$provider.access');

  Future<bool> connected(String provider) async =>
      (await token(provider))?.isNotEmpty ?? false;

  Future<void> disconnect(String provider) async {
    await _storage.delete(key: 'oauth.$provider.access');
    await _storage.delete(key: 'oauth.$provider.refresh');
    await _storage.delete(key: 'oauth.$provider.expiry');
  }

  Future<void> saveGeminiKey(String key) async =>
      _storage.write(key: 'gemini.apiKey', value: key.trim());

  Future<String?> geminiKey() => _storage.read(key: 'gemini.apiKey');

  Future<void> saveStripePaymentLink(String url) async =>
      _storage.write(key: 'stripe.paymentLink', value: url.trim());

  Future<String?> stripePaymentLink() => _storage.read(key: 'stripe.paymentLink');
}
