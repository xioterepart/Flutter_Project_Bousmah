import 'dart:convert';
import 'package:http/http.dart' as http;
import 'api_config.dart';

class ChatService {
  final http.Client _client;
  ChatService({http.Client? client}) : _client = client ?? http.Client();

  Future<String> askRag(String question, {List<Map<String, String>>? history}) async {
    final uri = Uri.parse(ApiConfig.ragUrl);
    final res = await _client.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'question': question,
        if (history != null)
          'history': history
              .map((m) => {'role': m['role'] ?? 'user', 'text': m['text'] ?? ''})
              .toList(),
      }),
    );
    if (res.statusCode >= 200 && res.statusCode < 300) {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      return (data['answer'] ?? '');
    }
    throw Exception('RAG call failed: ${res.statusCode}');
  }

  Future<String> askRagFt(String question, {List<Map<String, String>>? history}) async {
    final uri = Uri.parse(ApiConfig.ragFtUrl);
    final res = await _client.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'question': question,
        if (history != null)
          'history': history
              .map((m) => {'role': m['role'] ?? 'user', 'text': m['text'] ?? ''})
              .toList(),
      }),
    );
    if (res.statusCode >= 200 && res.statusCode < 300) {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      return (data['answer'] ?? '');
    }
    throw Exception('RAG+FT call failed: ${res.statusCode}');
  }

  Future<String> askPe(String question, {List<Map<String, String>>? history}) async {
    final uri = Uri.parse(ApiConfig.peUrl);
    final res = await _client.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'question': question,
        if (history != null)
          'history': history
              .map((m) => {'role': m['role'] ?? 'user', 'text': m['text'] ?? ''})
              .toList(),
      }),
    );
    if (res.statusCode >= 200 && res.statusCode < 300) {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      return (data['answer'] ?? '');
    }
    throw Exception('PE call failed: ${res.statusCode}');
  }

  Future<String> askLlm(String question, {List<Map<String, String>>? history}) async {
    final uri = Uri.parse(ApiConfig.llmUrl);
    final res = await _client.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'question': question,
        if (history != null)
          'history': history
              .map((m) => {'role': m['role'] ?? 'user', 'text': m['text'] ?? ''})
              .toList(),
      }),
    );
    if (res.statusCode >= 200 && res.statusCode < 300) {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      return (data['answer'] ?? '');
    }
    throw Exception('LLM call failed: ${res.statusCode}');
  }
}
