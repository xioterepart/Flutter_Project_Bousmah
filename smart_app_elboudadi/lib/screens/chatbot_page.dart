import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import '../services/chat_service.dart';
import '../services/mcp_service.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;

class ChatbotPage extends StatefulWidget {
  const ChatbotPage({super.key});

  @override
  State<ChatbotPage> createState() => _ChatbotPageState();
}

class _ChatbotPageState extends State<ChatbotPage> {
  final _controller = TextEditingController();
  final _chatService = ChatService();
  final _mcp = McpService();
  String _mode = 'RAG';
  String _response = '';
  bool _loading = false;
  Map<String, dynamic>? _predictResult;
  final List<Map<String, String>> _messages = [];

  final _modes = const [
    'RAG',
    'RAG + Fine-Tuning',
    'Prompt Engineering (PE)',
    'Agentic (MCP) — Weekly Report',
    'Agentic (MCP) — Predict + Metrics',
  ];

  Future<void> _send() async {
    final q = _controller.text.trim();
    if (q.isEmpty && !_mode.startsWith('Agentic')) return;
    setState(() { _loading = true; _response = ''; });
    try {
      if (_mode == 'RAG') {
        _messages.add({"role": "user", "text": q});
        final ans = await _chatService.askRag(q, history: _messages);
        setState(() { _response = ans; _predictResult = null; _messages.add({"role": "assistant", "text": ans}); _controller.clear(); });
      } else if (_mode == 'RAG + Fine-Tuning') {
        _messages.add({"role": "user", "text": q});
        final ans = await _chatService.askRagFt(q, history: _messages);
        setState(() { _response = ans; _predictResult = null; _messages.add({"role": "assistant", "text": ans}); _controller.clear(); });
      } else if (_mode == 'Prompt Engineering (PE)') {
        _messages.add({"role": "user", "text": q});
        final ans = await _chatService.askLlm(q, history: _messages);
        setState(() { _response = ans; _predictResult = null; _messages.add({"role": "assistant", "text": ans}); _controller.clear(); });
      } else if (_mode == 'Agentic (MCP) — Weekly Report') {
        final res = await _mcp.callTool(toolName: 'report');
        setState(() { _response = (res['result']?['report_markdown'] ?? ''); _predictResult = null; });
      } else if (_mode == 'Agentic (MCP) — Predict + Metrics') {
        final res = await _mcp.callTool(toolName: 'predict');
        final result = (res['result'] ?? {}) as Map<String, dynamic>;
        setState(() { _predictResult = result; _response = ''; });
      }
    } catch (e) {
      setState(() { _response = 'Erreur: $e'; _predictResult = null; });
    } finally {
      setState(() { _loading = false; });
    }
  }

  Future<void> _uploadPdfs() async {
    try {
      final res = await FilePicker.platform.pickFiles(
        allowMultiple: true,
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );
      if (res == null || res.files.isEmpty) return;
      final files = <http.MultipartFile>[];
      for (final f in res.files) {
        if (f.bytes != null && f.name.toLowerCase().endsWith('.pdf')) {
          files.add(http.MultipartFile.fromBytes('files', f.bytes!, filename: f.name));
        } else if (f.path != null && f.path!.toLowerCase().endsWith('.pdf')) {
          files.add(await http.MultipartFile.fromPath('files', f.path!));
        }
      }
      if (files.isEmpty) return;
      setState(() { _loading = true; });
      final resp = await _mcp.uploadPdfs(files);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Index reconstruit: ${resp['doc_count']} docs, ${resp['chunk_count']} excerpts')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur upload: $e')),
        );
      }
    } finally {
      setState(() { _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pushReplacementNamed(context, '/home'),
        ),
        title: const Text('EMSI Chatbot'),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildModeChips(),
            const SizedBox(height: 12),
            const SizedBox(height: 8),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade300),
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: const EdgeInsets.all(12),
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _buildResponseView(),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                if (!_mode.startsWith('Agentic'))
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      decoration: InputDecoration(
                        hintText: 'Posez votre question...',
                        filled: true,
                        fillColor: Colors.grey.shade100,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                      minLines: 1,
                      maxLines: 3,
                    ),
                  ),
                if (!_mode.startsWith('Agentic')) const SizedBox(width: 8),
                ElevatedButton.icon(
                  onPressed: _loading ? null : _send,
                  icon: Icon(_mode.startsWith('Agentic') ? Icons.play_arrow : Icons.send),
                  label: Text(_mode.startsWith('Agentic') ? 'Exécuter' : 'Envoyer'),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: _loading ? null : _uploadPdfs,
                  icon: const Icon(Icons.upload_file),
                  label: const Text('PDF RAG'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResponseView() {
    if (_mode == 'Agentic (MCP) — Predict + Metrics' && _predictResult != null) {
      final metrics = Map<String, dynamic>.from(_predictResult!['metrics'] ?? {});
      final overall = metrics['overall'] ?? {};
      final perStudent = List<Map<String, dynamic>>.from(metrics['per_student'] ?? []);
      final preds = List<Map<String, dynamic>>.from(_predictResult!['predictions'] ?? []);
      return ListView(
        padding: const EdgeInsets.symmetric(vertical: 4),
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _metricChip("Absence moy.", (overall['mean_absence_rate'] ?? 0).toStringAsFixed(2)),
              _metricChip("Retard moy.", (overall['mean_tardiness_rate'] ?? 0).toStringAsFixed(2)),
              _metricChip("Remise moy.", (overall['mean_submission_rate'] ?? 0).toStringAsFixed(2)),
              _metricChip("Concentration moy.", (overall['mean_concentration_index'] ?? 0).toStringAsFixed(2)),
            ],
          ),
          const SizedBox(height: 12),
          const Text("Top risques"),
          const SizedBox(height: 6),
          ...preds.map((p) => ListTile(
                dense: true,
                title: Text(p['student_id']?.toString() ?? ''),
                trailing: Text(((p['risk_score'] ?? 0) as num).toStringAsFixed(2)),
                subtitle: Text('CI: ' + ((p['concentration_index'] ?? 0) as num).toStringAsFixed(2)),
              )),
          if (perStudent.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Text("Détails par étudiant"),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: const [
                  DataColumn(label: Text('ID')),
                  DataColumn(label: Text('Absence')),
                  DataColumn(label: Text('Retard')),
                  DataColumn(label: Text('Remise')),
                  DataColumn(label: Text('Note courante')),
                  DataColumn(label: Text('Indice conc.')),
                ],
                rows: perStudent
                    .map(
                      (row) => DataRow(
                        cells: [
                          DataCell(Text((row['student_id'] ?? '').toString())),
                          DataCell(Text(((row['absence_rate'] ?? 0) as num).toStringAsFixed(2))),
                          DataCell(Text(((row['tardiness_rate'] ?? 0) as num).toStringAsFixed(2))),
                          DataCell(Text(((row['submission_rate'] ?? 0) as num).toStringAsFixed(2))),
                          DataCell(Text(((row['grade_current'] ?? 0) as num).toStringAsFixed(2))),
                          DataCell(Text(((row['concentration_index'] ?? 0) as num).toStringAsFixed(2))),
                        ],
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
        ],
      );
    }
    if (_mode == 'Agentic (MCP) — Weekly Report') {
      // Use a single scrollable + MarkdownBody (non-scrollable) to avoid internal ListView
      return SingleChildScrollView(
        child: MarkdownBody(data: _response.isEmpty ? ' ' : _response),
      );
    }
    return _buildChatList();
  }

  Widget _metricChip(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.teal.withOpacity(0.06),
        border: Border.all(color: Colors.teal.withOpacity(0.25)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.insights, size: 16, color: Colors.teal),
          const SizedBox(width: 6),
          Text('$label: $value'),
        ],
      ),
    );
  }

  Widget _buildModeChips() {
    return SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _modes.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final m = _modes[i];
          final selected = m == _mode;
          return ChoiceChip(
            label: Text(m),
            selected: selected,
            selectedColor: Colors.teal,
            labelStyle: TextStyle(color: selected ? Colors.white : Colors.black87),
            onSelected: (_) {
              setState(() {
                _mode = m;
                _response = '';
                _predictResult = null;
                _messages.clear();
              });
            },
          );
        },
      ),
    );
  }

  Widget _buildChatList() {
    if (_messages.isEmpty && _response.isNotEmpty) {
      return ListView(children: [
        _assistantBubble(_response),
      ]);
    }
    if (_messages.isEmpty) {
      return const Center(child: Text('Posez une question pour commencer.'));
    }
    return ListView.builder(
      itemCount: _messages.length,
      itemBuilder: (context, index) {
        final m = _messages[index];
        final isUser = m['role'] == 'user';
        return Align(
          alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 6),
            padding: const EdgeInsets.all(12),
            constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.8),
            decoration: BoxDecoration(
              color: isUser ? Colors.teal.withOpacity(0.1) : Colors.grey.shade100,
              borderRadius: BorderRadius.circular(14),
            ),
            child: isUser
                ? Text(m['text'] ?? '')
                : MarkdownBody(data: (m['text'] ?? '').isEmpty ? ' ' : m['text']!),
          ),
        );
      },
    );
  }

  Widget _assistantBubble(String text) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.all(12),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.8),
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(14),
        ),
        child: MarkdownBody(data: text.isEmpty ? ' ' : text),
      ),
    );
  }
}
