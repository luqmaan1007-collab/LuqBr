import 'dart:convert';
import 'package:http/http.dart' as http;

class AiReply {
  const AiReply({required this.text, required this.provider, required this.model});
  final String text;
  final String provider;
  final String model;
}

class AiRouter {
  AiRouter({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;
  static const _geminiKey = String.fromEnvironment('GEMINI_API_KEY');
  static const _geminiModel = String.fromEnvironment('GEMINI_MODEL', defaultValue: 'gemini-2.5-flash');

  String _clean(String value) => value.trim().replaceFirst(RegExp(r'/+$'), '');

  Future<List<String>> ollamaModels(String endpoint) async {
    final base = _clean(endpoint);
    if (base.isEmpty) return [];
    try {
      final response = await _client.get(Uri.parse('$base/api/tags')).timeout(const Duration(seconds: 5));
      if (response.statusCode != 200) return [];
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      return (body['models'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map((item) => item['name']?.toString() ?? '')
          .where((name) => name.isNotEmpty).toList();
    } catch (_) { return []; }
  }

  String _choose(List<String> models, String task) {
    if (models.isEmpty) return '';
    final t = task.toLowerCase();
    final hints = t.contains('code') || t.contains('program')
        ? ['coder', 'code', 'qwen']
        : t.contains('reason') || t.contains('plan')
            ? ['reason', 'r1', 'think', 'qwen']
            : ['instruct', 'llama', 'gemma', 'qwen'];
    for (final hint in hints) {
      for (final model in models) {
        if (model.toLowerCase().contains(hint)) return model;
      }
    }
    return models.first;
  }

  Future<AiReply> reply({
    required String prompt,
    required String agentName,
    required String instructions,
    required String ollamaEndpoint,
    String? geminiApiKey,
  }) async {
    final models = await ollamaModels(ollamaEndpoint);
    final local = _choose(models, '$agentName $instructions $prompt');
    final task = '$agentName $instructions $prompt'.toLowerCase();
    final codingTask = task.contains('code') || task.contains('program') || task.contains('debug');
    if (local.isNotEmpty && (_geminiKey.isEmpty || codingTask)) {
      try {
        return await _ollama(ollamaEndpoint, local, prompt, agentName, instructions);
      } catch (_) {
        if (_geminiKey.isEmpty) rethrow;
      }
    }
    final apiKey = (geminiApiKey ?? '').trim().isNotEmpty ? geminiApiKey!.trim() : _geminiKey;
    if (apiKey.isNotEmpty) {
      try {
        return await _gemini(prompt, agentName, instructions, apiKey);
      } catch (_) {
        if (local.isEmpty) rethrow;
      }
    }
    if (local.isNotEmpty) return _ollama(ollamaEndpoint, local, prompt, agentName, instructions);
    throw Exception('No AI provider is ready. Configure Gemini at build time or connect to an Ollama server with a downloaded model.');
  }

  Future<AiReply> _gemini(String prompt, String agentName, String instructions, String apiKey) async {
    final uri = Uri.https('generativelanguage.googleapis.com',
      '/v1beta/models/$_geminiModel:generateContent', {'key': apiKey});
    final response = await _client.post(uri,
      headers: {'content-type': 'application/json'},
      body: jsonEncode({
        'system_instruction': {'parts': [{'text': 'You are $agentName. $instructions Be clear and honest.'}]},
        'contents': [{'role': 'user', 'parts': [{'text': prompt}]}],
        'generationConfig': {'temperature': 0.7, 'maxOutputTokens': 2048}
      })).timeout(const Duration(seconds: 60));
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(body['error']?['message'] ?? 'Gemini request failed (${response.statusCode}).');
    }
    final candidates = body['candidates'] as List<dynamic>? ?? [];
    final parts = candidates.isEmpty ? <dynamic>[] : (candidates.first['content']?['parts'] as List<dynamic>? ?? []);
    final text = parts.whereType<Map<String, dynamic>>()
      .map((part) => part['text']?.toString() ?? '').join('\n').trim();
    if (text.isEmpty) throw Exception('Gemini returned an empty response.');
    return AiReply(text: text, provider: 'Gemini', model: _geminiModel);
  }

  Future<AiReply> _ollama(String endpoint, String model, String prompt, String agentName, String instructions) async {
    final response = await _client.post(Uri.parse('${_clean(endpoint)}/api/chat'),
      headers: {'content-type': 'application/json'},
      body: jsonEncode({
        'model': model, 'stream': false,
        'messages': [
          {'role': 'system', 'content': 'You are $agentName. $instructions'},
          {'role': 'user', 'content': prompt}
        ]
      })).timeout(const Duration(seconds: 120));
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(body['error'] ?? 'Ollama request failed (${response.statusCode}).');
    }
    final text = body['message']?['content']?.toString().trim() ?? '';
    if (text.isEmpty) throw Exception('Ollama returned an empty response.');
    return AiReply(text: text, provider: 'Ollama', model: model);
  }
}
