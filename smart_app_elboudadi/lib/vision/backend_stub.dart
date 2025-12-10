import 'package:image/image.dart' as img;

class VisionBackend {
  bool get ready => false;
  Future<bool> load(String modelAssetPath) async {
    return false;
  }
  Future<List<double>> classify(img.Image image) async {
    return <double>[];
  }
  void dispose() {}
}
