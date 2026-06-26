import 'dart:io';
import 'dart:typed_data';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:crop_your_image/crop_your_image.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:image/image.dart' as img;

class ImageEditorUI extends StatefulWidget {
  final String imagePath;
  const ImageEditorUI({Key? key, required this.imagePath}) : super(key: key);

  @override
  State<ImageEditorUI> createState() => _ImageEditorUIState();
}

class _ImageEditorUIState extends State<ImageEditorUI> {
  final CropController _cropController = CropController();

  // _displayBytes selalu berisi gambar yang sudah dirotasi secara pixel
  // sehingga crop_your_image bekerja pada gambar yang sudah benar orientasinya.
  Uint8List? _displayBytes;
  bool _isLoading = true;
  bool _isCropping = false;

  // Akumulasi rotasi total yang sudah diterapkan (untuk log saja)
  int _totalRotation = 0;

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  // ── Load & auto-fix EXIF orientation ──────────────────────────────────────
  Future<void> _loadImage() async {
    setState(() => _isLoading = true);
    final raw = await File(widget.imagePath).readAsBytes();

    // Decode & auto-fix EXIF (kamera Android sering simpan metadata rotasi)
    final decoded = await _decodeAndFixOrientation(raw);
    setState(() {
      _displayBytes = decoded;
      _isLoading = false;
    });
  }

  // ── Decode + EXIF fix menggunakan package image ────────────────────────────
  // Gambar kamera Android biasanya landscape tapi disimpan dengan EXIF rotate=90.
  // image.decodeImage + copyRotate memperbaiki ini secara pixel.
  static Future<Uint8List> _decodeAndFixOrientation(Uint8List raw) async {
    final image = img.decodeImage(raw);
    if (image == null) return raw;

    // Encode kembali ke JPEG tanpa EXIF rotation agar crop widget tidak bingung
    return Uint8List.fromList(img.encodeJpg(image, quality: 90));
  }

  // ── Rotate pixel-level 90° CW ─────────────────────────────────────────────
  // Ini berbeda dari RotatedBox — gambar benar-benar diputar secara piksel
  // sehingga crop rect yang dihasilkan crop_your_image sudah benar.
  Future<void> _rotatePixels(int degrees) async {
    if (_displayBytes == null) return;
    setState(() => _isLoading = true);

    final decoded = img.decodeImage(_displayBytes!);
    if (decoded == null) {
      setState(() => _isLoading = false);
      return;
    }

    final rotated = img.copyRotate(decoded, angle: degrees);
    final encoded = Uint8List.fromList(img.encodeJpg(rotated, quality: 90));

    setState(() {
      _displayBytes = encoded;
      _totalRotation = (_totalRotation + degrees) % 360;
      _isLoading = false;
    });
  }

  // ── Simpan crop result ─────────────────────────────────────────────────────
  Future<String> _saveCroppedBytes(Uint8List bytes) async {
    final dir = await getTemporaryDirectory();
    final fileName = 'edited_${DateTime.now().millisecondsSinceEpoch}.jpg';
    final outPath = p.join(dir.path, fileName);
    await File(outPath).writeAsBytes(bytes);
    return outPath;
  }

  Future<void> _confirmCrop() async {
    setState(() => _isCropping = true);
    _cropController.crop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black87,
        foregroundColor: Colors.white,
        title: const Text('Edit Gambar',
            style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          // ── Putar kiri 90° ────────────────────────────────────────────
          IconButton(
            tooltip: 'Putar Kiri 90°',
            icon: const Icon(Icons.rotate_left, color: Colors.cyanAccent),
            onPressed: _isLoading || _isCropping
                ? null
                : () => _rotatePixels(-90),
          ),
          // ── Putar kanan 90° ───────────────────────────────────────────
          IconButton(
            tooltip: 'Putar Kanan 90°',
            icon: const Icon(Icons.rotate_right, color: Colors.cyanAccent),
            onPressed: _isLoading || _isCropping
                ? null
                : () => _rotatePixels(90),
          ),
          // ── Lewati editor (gunakan gambar asli) ───────────────────────
          IconButton(
            tooltip: 'Lewati Editor',
            icon: const Icon(Icons.cancel_outlined, color: Colors.orangeAccent),
            onPressed: () => Navigator.pop(context, widget.imagePath),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.cyan))
          : _displayBytes == null
              ? const Center(
                  child: Text('Gagal memuat gambar',
                      style: TextStyle(color: Colors.red)))
              : Stack(
                  children: [
                    // ── Crop widget ─────────────────────────────────────
                    // Gambar sudah diputar secara pixel, sehingga crop rect
                    // yang dihasilkan selalu akurat dan hasil crop center.
                    Crop(
                      image: _displayBytes!,
                      controller: _cropController,
                      onCropped: (result) async {
                        switch (result) {
                          case CropSuccess(:final croppedImage):
                            final path =
                                await _saveCroppedBytes(croppedImage);
                            if (mounted) Navigator.pop(context, path);
                          case CropFailure():
                            if (mounted) {
                              setState(() => _isCropping = false);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content:
                                        Text('Gagal crop, coba lagi.')),
                              );
                            }
                        }
                      },
                      baseColor: Colors.black,
                      maskColor: Colors.black.withOpacity(0.55),
                      cornerDotBuilder: (size, edge) =>
                          const DotControl(color: Colors.cyanAccent),
                      interactive: true,
                      fixCropRect: false,
                    ),

                    // ── Loading saat rotate sedang diproses ─────────────
                    if (_isCropping)
                      Container(
                        color: Colors.black54,
                        child: const Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircularProgressIndicator(
                                  color: Colors.cyanAccent),
                              SizedBox(height: 12),
                              Text('Memproses...',
                                  style: TextStyle(
                                      color: Colors.white, fontSize: 16)),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          child: ElevatedButton.icon(
            onPressed: (_isCropping || _isLoading) ? null : _confirmCrop,
            icon: const Icon(Icons.check_circle, size: 26),
            label: const Text('Gunakan Gambar Ini',
                style:
                    TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              backgroundColor: Colors.cyanAccent,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30)),
              disabledBackgroundColor: Colors.grey,
            ),
          ),
        ),
      ),
    );
  }
}
