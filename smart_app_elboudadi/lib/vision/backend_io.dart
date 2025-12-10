import 'dart:typed_data';
import 'package:tflite_flutter/tflite_flutter.dart' as tfl;
import 'package:image/image.dart' as img;

class VisionBackend {
  tfl.Interpreter? _interpreter;
  List<int>? _inputShape;
  List<int>? _outputShape;
  tfl.TensorType? _inputType;
  tfl.TensorType? _outputType;

  bool get ready => _interpreter != null;

  Future<bool> load(String modelAssetPath) async {
    try {
      _interpreter = await tfl.Interpreter.fromAsset(modelAssetPath);
      _bindShapes();
      return true;
    } catch (_) {
      try {
        _interpreter = await tfl.Interpreter.fromAsset('models/fruit_model.tflite');
        _bindShapes();
        return true;
      } catch (e) {
        _interpreter = null;
        return false;
      }
    }
  }

  void _bindShapes() {
    if (_interpreter == null) return;
    final inT = _interpreter!.getInputTensors().first;
    final outT = _interpreter!.getOutputTensors().first;
    _inputShape = List<int>.from(inT.shape);
    _outputShape = List<int>.from(outT.shape);
    _inputType = inT.type;
    _outputType = outT.type;
  }

  Future<List<double>> classify(img.Image image) async {
    final interpreter = _interpreter;
    if (interpreter == null) return <double>[];
    final inputShape = _inputShape ?? interpreter.getInputTensors().first.shape;
    final outputShape = _outputShape ?? interpreter.getOutputTensors().first.shape;
    final inputType = _inputType ?? interpreter.getInputTensors().first.type;
    final outputType = _outputType ?? interpreter.getOutputTensors().first.type;

    int height, width, channels;
    if (inputShape.length == 4) {
      height = inputShape[1];
      width = inputShape[2];
      channels = inputShape[3];
    } else if (inputShape.length == 3) {
      height = inputShape[0];
      width = inputShape[1];
      channels = inputShape[2];
    } else {
      height = 224;
      width = 224;
      channels = 3;
    }

    final resized = img.copyResize(image, width: width, height: height);

    // Prepare input buffer
    final int pixelCount = width * height * channels;
    late Object inputBuffer;
    if (inputType == tfl.TensorType.float32) {
      final data = Float32List(pixelCount);
      int i = 0;
      for (int y = 0; y < height; y++) {
        for (int x = 0; x < width; x++) {
          final p = resized.getPixel(x, y);
          final r = p.r.toDouble();
          final g = p.g.toDouble();
          final b = p.b.toDouble();
          data[i++] = (r - 127.5) / 127.5;
          data[i++] = (g - 127.5) / 127.5;
          data[i++] = (b - 127.5) / 127.5;
          if (channels == 4) {
            // alpha normalized to [0,1]
            final a = p.a.toDouble();
            data[i++] = a / 255.0;
          }
        }
      }
      inputBuffer = data;
    } else {
      final data = Uint8List(pixelCount);
      int i = 0;
      for (int y = 0; y < height; y++) {
        for (int x = 0; x < width; x++) {
          final p = resized.getPixel(x, y);
          data[i++] = p.r.toInt();
          data[i++] = p.g.toInt();
          data[i++] = p.b.toInt();
          if (channels == 4) {
            data[i++] = p.a.toInt();
          }
        }
      }
      inputBuffer = data;
    }

    // Prepare output buffer
    final outputElementCount = outputShape.reduce((a, b) => a * b);
    late Object outputBuffer;
    switch (outputType) {
      case tfl.TensorType.float32:
        outputBuffer = Float32List(outputElementCount);
        break;
      case tfl.TensorType.int32:
        outputBuffer = Int32List(outputElementCount);
        break;
      case tfl.TensorType.int64:
        outputBuffer = Int64List(outputElementCount);
        break;
      case tfl.TensorType.uint8:
        outputBuffer = Uint8List(outputElementCount);
        break;
      default:
        outputBuffer = Float32List(outputElementCount);
        break;
    }

    interpreter.run(inputBuffer, outputBuffer);

    if (outputBuffer is Float32List) {
      return outputBuffer.toList();
    } else if (outputBuffer is Int32List) {
      return outputBuffer.map((e) => e.toDouble()).toList();
    } else if (outputBuffer is Int64List) {
      return outputBuffer.map((e) => e.toDouble()).toList();
    } else if (outputBuffer is Uint8List) {
      return outputBuffer.map((e) => e.toDouble()).toList();
    }
    return <double>[];
  }

  void dispose() {
    _interpreter?.close();
    _interpreter = null;
  }
}
