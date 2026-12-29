import 'dart:convert';
import 'package:http/http.dart' as http;

class McpTool {
  const McpTool({required this.serverId, required this.name, this.description = '', this.inputSchema = const {}});
  final String serverId;
  final String name;
  final String description;
  final Map<String, dynamic> inputSchema;
}

class McpServerConfig {
  const McpServerConfig({required this.id, required this.name, required this.endpoint, this.bearerToken = '', this.oauthClientId = ''});
  final String id, name, endpoint, bearerToken, oauthClientId;
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'endpoint': endpoint, 'bearerToken': '', 'oauthClientId': oauthClientId};
  factory McpServerConfig.fromJson(Map<String, dynamic> j) => McpServerConfig(
    id: j['id'], name: j['name'], endpoint: j['endpoint'], bearerToken: j['bearerToken'] ?? '', oauthClientId: j['oauthClientId'] ?? '');
}

class SinoMcpClient {
  SinoMcpClient({http.Client? client}) : _http = client ?? http.Client();
  final http.Client _http;
  final Map<String, String> _sessions = {};
  final Map<String, String> _protocolVersions = {};
  int _requestId = 0;

  Future<Map<String, dynamic>> _request(McpServerConfig server, String method, [Map<String, dynamic>? params]) async {
    final uri = Uri.parse(server.endpoint);
    final headers = <String, String>{
      'content-type': 'application/json',
      'accept': 'application/json, text/event-stream',
    };
    if (server.bearerToken.isNotEmpty) headers['authorization'] = 'Bearer ${server.bearerToken}';
    final session = _sessions[server.id];
    if (session != null) headers['mcp-session-id'] = session;
    final protocolVersion = _protocolVersions[server.id];
    if (protocolVersion != null) headers['mcp-protocol-version'] = protocolVersion;
    final id = ++_requestId;
    final response = await _http.post(uri, headers: headers, body: jsonEncode({
      'jsonrpc': '2.0', 'id': id, 'method': method, if (params != null) 'params': params,
    })).timeout(const Duration(seconds: 45));
    final newSession = response.headers['mcp-session-id'];
    if (newSession != null) _sessions[server.id] = newSession;
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('MCP server ${server.name} returned HTTP ${response.statusCode}: ${response.body}');
    }
    final body = _decodeResponse(response.body);
    if (body['error'] != null) throw Exception(body['error']['message'] ?? 'MCP request failed');
    return (body['result'] as Map<String, dynamic>? ?? {});
  }

  Map<String, dynamic> _decodeResponse(String raw) {
    final trimmed = raw.trim();
    if (trimmed.startsWith('{')) return jsonDecode(trimmed) as Map<String, dynamic>;
    for (final line in trimmed.split('\n')) {
      if (line.startsWith('data:')) {
        final data = line.substring(5).trim();
        if (data.startsWith('{')) return jsonDecode(data) as Map<String, dynamic>;
      }
    }
    throw Exception('MCP server returned no JSON-RPC response.');
  }

  Future<void> _notify(McpServerConfig server, String method) async {
    final headers = <String, String>{'content-type': 'application/json'};
    if (server.bearerToken.isNotEmpty) headers['authorization'] = 'Bearer ${server.bearerToken}';
    final session = _sessions[server.id];
    if (session != null) headers['mcp-session-id'] = session;
    final version = _protocolVersions[server.id];
    if (version != null) headers['mcp-protocol-version'] = version;
    await _http.post(Uri.parse(server.endpoint), headers: headers, body: jsonEncode({'jsonrpc': '2.0', 'method': method}));
  }

  Future<List<McpTool>> connectAndListTools(McpServerConfig server) async {
    final initialized = await _request(server, 'initialize', {
      'protocolVersion': '2025-11-25',
      'capabilities': <String, dynamic>{},
      'clientInfo': {'name': 'Sino Bot', 'version': '1.0.0'},
    });
    final version = initialized['protocolVersion']?.toString();
    if (version != null) _protocolVersions[server.id] = version;
    await _notify(server, 'notifications/initialized');
    final tools = await _request(server, 'tools/list');
    return (tools['tools'] as List<dynamic>? ?? []).whereType<Map<String, dynamic>>().map((t) => McpTool(
      serverId: server.id,
      name: t['name']?.toString() ?? '',
      description: t['description']?.toString() ?? '',
      inputSchema: t['inputSchema'] as Map<String, dynamic>? ?? const {},
    )).where((t) => t.name.isNotEmpty).toList();
  }

  Future<dynamic> callTool(McpServerConfig server, String name, Map<String, dynamic> arguments) async {
    final result = await _request(server, 'tools/call', {'name': name, 'arguments': arguments});
    if (result['isError'] == true) throw Exception('MCP tool $name reported an error.');
    return result['content'] ?? result;
  }

  Future<void> disconnect(McpServerConfig server) async {
    final session = _sessions.remove(server.id);
    _protocolVersions.remove(server.id);
    if (session == null) return;
    try {
      await _http.delete(Uri.parse(server.endpoint), headers: {'mcp-session-id': session});
    } catch (_) {}
  }
}
