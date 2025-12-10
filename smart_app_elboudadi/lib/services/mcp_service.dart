import 'dart:convert';
import 'package:http/http.dart' as http;
import 'api_config.dart';

class McpService {
  final http.Client _client;
  McpService({http.Client? client}) : _client = client ?? http.Client();

  Future<Map<String, dynamic>> callTool({
    required String toolName,
    Map<String, dynamic>? args,
  }) async {
    final uri = Uri.parse('${ApiConfig.mcpBaseUrl}/mcp/call');
    final body = jsonEncode({
      'tool_name': toolName,
      'args': args ?? {},
    });
    final res = await _client.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: body,
    );
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return jsonDecode(res.body) as Map<String, dynamic>;
    }
    throw Exception('MCP call failed: ${res.statusCode} ${res.body}');
  }

  Future<Map<String, dynamic>> uploadPdfs(List<http.MultipartFile> files) async {
    final uri = Uri.parse('${ApiConfig.mcpBaseUrl}/rag/upload');
    final req = http.MultipartRequest('POST', uri);
    req.files.addAll(files);
    final streamed = await req.send();
    final res = await http.Response.fromStream(streamed);
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return jsonDecode(res.body) as Map<String, dynamic>;
    }
    throw Exception('Upload failed: ${res.statusCode} ${res.body}');
  }
}
