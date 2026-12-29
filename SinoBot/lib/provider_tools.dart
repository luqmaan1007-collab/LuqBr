import 'dart:convert';
import 'package:http/http.dart' as http;
import 'oauth_service.dart';

class SinoProviderTools {
  SinoProviderTools(this.oauth, {http.Client? client}) : _http = client ?? http.Client();
  final SinoOAuth oauth;
  final http.Client _http;

  Future<Map<String, dynamic>> _google(String path, {String method = 'GET', Map<String, dynamic>? body}) async {
    final token = await oauth.token('google');
    if (token == null || token.isEmpty) throw Exception('Connect Google first.');
    final response = await _http.openUrl(method, Uri.https('gmail.googleapis.com', path));
    response.headers.set('authorization', 'Bearer $token');
    response.headers.set('content-type', 'application/json');
    if (body != null) response.write(jsonEncode(body));
    final result = await response.close();
    final text = await result.transform(utf8.decoder).join();
    if (result.statusCode < 200 || result.statusCode >= 300) throw Exception('Google API returned HTTP ${result.statusCode}: $text');
    return text.isEmpty ? <String, dynamic>{} : jsonDecode(text) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> gmailMessages({String query = 'in:anywhere', int limit = 10}) async {
    final token = await oauth.token('google');
    if (token == null || token.isEmpty) throw Exception('Connect Google first.');
    final uri = Uri.https('gmail.googleapis.com', '/gmail/v1/users/me/messages', {'q': query, 'maxResults': '$limit'});
    final response = await _http.get(uri, headers: {'authorization': 'Bearer $token'});
    if (response.statusCode < 200 || response.statusCode >= 300) throw Exception('Gmail API returned HTTP ${response.statusCode}: ${response.body}');
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> calendarEvents({int limit = 10}) async {
    final token = await oauth.token('google');
    if (token == null || token.isEmpty) throw Exception('Connect Google first.');
    final uri = Uri.https('www.googleapis.com', '/calendar/v3/calendars/primary/events', {
      'maxResults': '$limit', 'orderBy': 'startTime', 'singleEvents': 'true',
      'timeMin': DateTime.now().toUtc().toIso8601String(),
    });
    final response = await _http.get(uri, headers: {'authorization': 'Bearer $token'});
    if (response.statusCode < 200 || response.statusCode >= 300) throw Exception('Calendar API returned HTTP ${response.statusCode}: ${response.body}');
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> sendGmail({required String to, required String subject, required String body}) async {
    final token = await oauth.token('google');
    if (token == null || token.isEmpty) throw Exception('Connect Google first.');
    final mime = 'To: $to\r\nSubject: $subject\r\nMIME-Version: 1.0\r\nContent-Type: text/plain; charset=UTF-8\r\n\r\n$body';
    final raw = base64Url.encode(utf8.encode(mime)).replaceAll('=', '');
    final response = await _http.post(Uri.https('gmail.googleapis.com', '/gmail/v1/users/me/messages/send'),
      headers: {'authorization': 'Bearer $token', 'content-type': 'application/json'},
      body: jsonEncode({'raw': raw}));
    if (response.statusCode < 200 || response.statusCode >= 300) throw Exception('Gmail send failed: ${response.body}');
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<List<dynamic>> githubRepositories() async {
    final token = await oauth.token('github');
    if (token == null || token.isEmpty) throw Exception('Connect GitHub first.');
    final response = await _http.get(Uri.https('api.github.com', '/user/repos', {'sort': 'updated', 'per_page': '30'}),
      headers: {'authorization': 'Bearer $token', 'accept': 'application/vnd.github+json', 'x-github-api-version': '2022-11-28'});
    if (response.statusCode < 200 || response.statusCode >= 300) throw Exception('GitHub API returned HTTP ${response.statusCode}: ${response.body}');
    return jsonDecode(response.body) as List<dynamic>;
  }

  Future<Map<String, dynamic>> createGitHubIssue({required String repository, required String title, required String body}) async {
    final token = await oauth.token('github');
    if (token == null || token.isEmpty) throw Exception('Connect GitHub first.');
    final parts = repository.split('/');
    if (parts.length != 2 || parts.any((p) => p.trim().isEmpty)) throw const FormatException('Repository must be owner/name.');
    final response = await _http.post(Uri.https('api.github.com', '/repos/${parts[0]}/${parts[1]}/issues'),
      headers: {'authorization': 'Bearer $token', 'accept': 'application/vnd.github+json', 'x-github-api-version': '2022-11-28', 'content-type': 'application/json'},
      body: jsonEncode({'title': title, 'body': body}));
    if (response.statusCode < 200 || response.statusCode >= 300) throw Exception('GitHub issue creation failed: ${response.body}');
    return jsonDecode(response.body) as Map<String, dynamic>;
  }
}
