import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:image_picker/image_picker.dart';
import 'package:image/image.dart' as img;
import 'dart:math' as math;
import 'package:flutter/foundation.dart' show kIsWeb;
import '../vision/backend_stub.dart'
    if (dart.library.io) '../vision/backend_io.dart';

class FruitPredictionPage extends StatefulWidget {
  const FruitPredictionPage({Key? key}) : super(key: key);

  @override
  _FruitPredictionPageState createState() => _FruitPredictionPageState();
}

class _FruitPredictionPageState extends State<FruitPredictionPage> {
  final String modelPath = 'assets/models/fruit_model.tflite';
  final String labelsPath = 'assets/models/labels.txt';
  bool _modelExists = false;
  List<String> _labels = [];
  final _picker = ImagePicker();
  final _backend = VisionBackend();
  bool _backendReady = false;
  bool _loading = false;
  Uint8List? _previewBytes;
  String _predLabel = '';
  double _predConf = 0.0;
  String _status = '';

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    bool modelOk = false;
    List<String> labels = [];
    try {
      await rootBundle.load(modelPath);
      modelOk = true;
    } catch (_) {
      modelOk = false;
    }
    try {
      final txt = await rootBundle.loadString(labelsPath);
      labels = txt.split('\n').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    } catch (_) {
      labels = [];
    }
    if (!mounted) return;
    bool backendOk = false;
    if (!kIsWeb) {
      try {
        backendOk = await _backend.load(modelPath);
      } catch (e) {
        _status = 'Erreur chargement modèle: $e';
      }
    } else {
      _status = "La prédiction hors-ligne n'est pas disponible sur le Web.";
    }
    setState(() {
      _modelExists = modelOk;
      _labels = labels;
      _backendReady = backendOk;
    });
  }

  Future<void> _pickAndPredict() async {
    if (!_backendReady) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Modèle non prêt. Vérifiez les assets.')),
      );
      return;
    }
    try {
      final imgFile = await _picker.pickImage(source: ImageSource.gallery);
      if (imgFile == null) return;
      final bytes = await imgFile.readAsBytes();
      final decoded = img.decodeImage(bytes);
      if (decoded == null) {
        throw Exception('Impossible de lire l’image');
      }
      setState(() {
        _loading = true;
        _status = '';
        _previewBytes = bytes;
        _predLabel = '';
        _predConf = 0.0;
      });
      final scores = await _backend.classify(decoded);
      if (scores.isEmpty) throw Exception('Aucun score retourné');
      final probs = _softmax(scores);
      int bestIdx = 0;
      double best = probs[0];
      for (int i = 1; i < probs.length; i++) {
        if (probs[i] > best) {
          best = probs[i];
          bestIdx = i;
        }
      }
      final lbl = bestIdx < _labels.length ? _labels[bestIdx] : 'Unknown';
      if (!mounted) return;
      setState(() {
        _predLabel = lbl;
        _predConf = best;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _status = 'Erreur: $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  List<double> _softmax(List<double> x) {
    if (x.isEmpty) return x;
    final maxV = x.reduce((a, b) => a > b ? a : b);
    double sum = 0;
    final exps = List<double>.filled(x.length, 0);
    for (int i = 0; i < x.length; i++) {
      final v = (x[i] - maxV);
      final ev = v > 80 ? double.infinity : (v < -80 ? 0.0 : math.exp(v));
      exps[i] = ev.isInfinite ? double.maxFinite : ev;
      sum += exps[i];
    }
    if (sum == 0) return List<double>.filled(x.length, 0);
    for (int i = 0; i < exps.length; i++) {
      exps[i] = exps[i] / sum;
    }
    return exps;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Fruit Recognition'),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(child: Text('Modèle: $modelPath')),
                const SizedBox(width: 8),
                Chip(
                  label: Text(_modelExists ? 'Modèle OK' : 'Manquant'),
                  backgroundColor: _modelExists ? Colors.teal.shade100 : Colors.red.shade100,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text('Labels: ${_labels.length}'),
            if (_status.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(_status, style: const TextStyle(color: Colors.red)),
            ],
            const SizedBox(height: 16),
            Expanded(
              child: Column(
                children: [
                  if (_previewBytes != null)
                    Container(
                      height: 220,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Image.memory(_previewBytes!, fit: BoxFit.cover, width: double.infinity),
                    )
                  else
                    Container(
                      height: 220,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: const Text('Aucune image sélectionnée'),
                    ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: _loading ? null : _pickAndPredict,
                    icon: const Icon(Icons.image_search),
                    label: Text(_loading ? 'Analyse...' : 'Choisir une image'),
                  ),
                  const SizedBox(height: 12),
                  if (_loading) const CircularProgressIndicator(),
                  if (!_loading && _predLabel.isNotEmpty) ...[
                    Text(
                      'Prédiction: $_predLabel',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    Text('Confiance: ${_predConf.toStringAsFixed(2)}'),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}