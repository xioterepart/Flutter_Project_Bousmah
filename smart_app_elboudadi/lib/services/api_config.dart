import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform;

class ApiConfig {
  static String _hostForPort(String port) {
    if (kIsWeb) return 'http://127.0.0.1:$port';
    if (defaultTargetPlatform == TargetPlatform.android) return 'http://10.0.2.2:$port';
    return 'http://127.0.0.1:$port';
  }

  static String mcpBaseUrl = _hostForPort('8010');
  static String ragUrl = mcpBaseUrl + '/chat/rag';
  static String ragFtUrl = mcpBaseUrl + '/chat/rag-ft';
  static String peUrl = mcpBaseUrl + '/chat/pe';
  static String llmUrl = mcpBaseUrl + '/chat/llm';
}
