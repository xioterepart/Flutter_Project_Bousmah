import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:camera/camera.dart';
import '../vision/backend_stub.dart'
    if (dart.library.io) '../vision/backend_io.dart';
import 'dart:async';
import 'dart:math' as math;
import 'package:image/image.dart' as img;

class VisionPage extends StatefulWidget {
  const VisionPage({super.key});

  @override
  State<VisionPage> createState() => _VisionPageState();
}

class _VisionPageState extends State<VisionPage> {
  final String modelPath = 'assets/models/fruit_model.tflite';
  final String labelsPath = 'assets/models/labels.txt';
  bool _modelExists = false;
  CameraController? _cameraController;
  bool _cameraInitialized = false;
  String _status = '';
  final VisionBackend _backend = VisionBackend();
  bool _backendReady = false;
  List<String> _labels = [];
  bool _streaming = false;
  bool _busy = false;
  DateTime? _lastTs;
  String _predLabel = '';
  double _predConf = 0.0;

  @override
  void initState() {
    super.initState();
    _initVision();
  }

  Future<void> _checkModel() async {
    try {
      await rootBundle.load(modelPath);
      setState(() => _modelExists = true);
    } catch (_) {
      setState(() => _modelExists = false);
    }
  }

  Future<void> _loadLabels() async {
    try {
      final txt = await rootBundle.loadString(labelsPath);
      final lines = txt.split('\n').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
      setState(() { _labels = lines; });
    } catch (_) {
      setState(() { _labels = []; });
    }
  }

  Future<void> _loadInterpreter() async {
    try {
      final ok = await _backend.load(modelPath);
      setState(() {
        _backendReady = ok;
        _status = _status.isEmpty ? (ok ? 'Modèle chargé.' : 'Échec chargement modèle.') : _status;
      });
    } catch (e) {
      setState(() { _status = "Erreur chargement modèle: $e"; });
    }
  }

  Future<void> _initVision() async {
    await _checkModel();
    if (!mounted) return;
    if (kIsWeb) {
      setState(() {
        _status = "La détection TFLite en temps réel n'est pas disponible sur le Web. Lancez l'application sur Windows ou Android.";
      });
      await _loadLabels();
      return;
    }
    await _loadLabels();
    await _loadInterpreter();
    try {
      final cameras = await availableCameras();
      if (!mounted) return;
      if (cameras.isEmpty) {
        setState(() {
          _status = 'Aucune caméra trouvée sur cet appareil.';
        });
        return;
      }
      final controller = CameraController(
        cameras.first,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.yuv420,
      );
      await controller.initialize();
      if (!mounted) {
        controller.dispose();
        return;
      }
      setState(() {
        _cameraController = controller;
        _cameraInitialized = true;
        _status = _modelExists
            ? 'Caméra prête. Modèle TFLite détecté.'
            : 'Caméra prête. Aucun modèle fruit_model.tflite trouvé dans les assets.';
      });
      _startStream();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _status = "Erreur lors de l'initialisation de la caméra: $e";
      });
    }
  }

  void _startStream() {
    if (_streaming || _cameraController == null || !_backendReady) return;
    _streaming = true;
    _cameraController!.startImageStream((image) => _onFrame(image));
  }

  Future<void> _onFrame(CameraImage image) async {
    if (_busy) return;
    final now = DateTime.now();
    if (_lastTs != null && now.difference(_lastTs!) < const Duration(milliseconds: 500)) return;
    _busy = true;
    _lastTs = now;
    try {
      final rgb = _yuv420ToImage(image);
      final scores = await _backend.classify(rgb);
      if (scores.isNotEmpty) {
        final sm = _softmax(scores);
        int idx = 0;
        double best = sm[0];
        for (int i = 1; i < sm.length; i++) {
          if (sm[i] > best) {
            best = sm[i];
            idx = i;
          }
        }
        String lbl = idx < _labels.length ? _labels[idx] : 'Unknown';
        if (mounted) {
          setState(() {
            _predLabel = lbl;
            _predConf = best;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() { _status = 'Erreur traitement image: $e'; });
      }
    } finally {
      _busy = false;
    }
  }

  img.Image _yuv420ToImage(CameraImage image) {
    final w = image.width;
    final h = image.height;
    final uvRowStride = image.planes[1].bytesPerRow;
    final uvPixelStride = image.planes[1].bytesPerPixel ?? 2;
    final img.Image out = img.Image(width: w, height: h);
    final p0 = image.planes[0].bytes;
    final p1 = image.planes[1].bytes;
    final p2 = image.planes[2].bytes;
    for (int y = 0; y < h; y++) {
      final yp = y * image.planes[0].bytesPerRow;
      final uvRow = (y >> 1) * uvRowStride;
      for (int x = 0; x < w; x++) {
        final int yi = p0[yp + x];
        final int uvIndex = uvRow + (x >> 1) * uvPixelStride;
        final int u = p1[uvIndex];
        final int v = p2[uvIndex];
        double yf = yi.toDouble();
        double uf = u.toDouble() - 128.0;
        double vf = v.toDouble() - 128.0;
        int r = (yf + 1.402 * vf).round();
        int g = (yf - 0.344136 * uf - 0.714136 * vf).round();
        int b = (yf + 1.772 * uf).round();
        if (r < 0) r = 0; else if (r > 255) r = 255;
        if (g < 0) g = 0; else if (g > 255) g = 255;
        if (b < 0) b = 0; else if (b > 255) b = 255;
        out.setPixelRgb(x, y, r, g, b);
      }
    }
    return out;
  }

  List<double> _softmax(List<double> x) {
    if (x.isEmpty) return x;
    double maxV = x.reduce((a, b) => a > b ? a : b);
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
  void dispose() {
    _cameraController?.dispose();
    _backend.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Vision (TFLite)')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Modèle: $modelPath', style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(
              _modelExists
                  ? 'Modèle TFLite détecté dans les assets.'
                  : 'Aucun modèle détecté. Ajoutez assets/models/detect.tflite puis relancez.',
            ),
            const SizedBox(height: 16),
            if (kIsWeb)
              const Text(
                  "La détection temps réel avec TFLite n'est pas disponible sur le Web. Lancez l'application sur Windows (flutter run -d windows) ou Android."),
            if (!kIsWeb) ...[
              if (_cameraInitialized && _cameraController != null) ...[
                SizedBox(
                  height: 320,
                  child: AspectRatio(
                    aspectRatio: _cameraController!.value.aspectRatio,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        CameraPreview(_cameraController!),
                        Align(
                          alignment: Alignment.bottomLeft,
                          child: Container(
                            margin: const EdgeInsets.all(12),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8)),
                            child: Text(
                              _predLabel.isEmpty ? '...' : '$_predLabel (${_predConf.toStringAsFixed(2)})',
                              style: const TextStyle(color: Colors.white, fontSize: 16),
                            ),
                          ),
                        )
                      ],
                    ),
                  ),
                ),
              ] else ...[
                const SizedBox(
                  height: 320,
                  child: Center(child: CircularProgressIndicator()),
                ),
              ],
            ],
            const SizedBox(height: 16),
            if (_status.isNotEmpty) Text(_status),
          ],
        ),
      ),
    );
  }
}
