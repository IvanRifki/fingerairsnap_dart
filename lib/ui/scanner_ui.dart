import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import '../services/biometric_service.dart';
import 'image_editor_ui.dart';

class ScannerUI extends StatefulWidget {
  final List<CameraDescription> cameras;
  final bool isRegistering;
  final String? userName;

  const ScannerUI({
    Key? key,
    required this.cameras,
    required this.isRegistering,
    this.userName,
  }) : super(key: key);

  @override
  State<ScannerUI> createState() => _ScannerUIState();
}

class _ScannerUIState extends State<ScannerUI>
    with SingleTickerProviderStateMixin {
  late CameraController _controller;
  bool _controllerReady = false;
  final BiometricService _biometricService = BiometricService();

  bool _isProcessing = false;
  String _result = "Ketuk layar untuk fokus, lalu ambil gambar";
  int _selectedCameraIndex = 0;
  FlashMode _flashMode = FlashMode.off;

  // ── Tap-to-focus ──────────────────────────────────────────────────────────
  Offset? _focusPoint;
  late AnimationController _focusAnim;
  late Animation<double> _focusScale;
  late Animation<double> _focusOpacity;

  @override
  void initState() {
    super.initState();

    _focusAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _focusScale = Tween<double>(begin: 1.5, end: 1.0).animate(
      CurvedAnimation(parent: _focusAnim, curve: Curves.easeOut),
    );
    _focusOpacity = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.0), weight: 65),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0), weight: 35),
    ]).animate(_focusAnim);

    _initializeCamera(widget.cameras.isNotEmpty ? 0 : -1);
  }

  @override
  void dispose() {
    _focusAnim.dispose();
    if (_controllerReady) {
      _controller.setFlashMode(FlashMode.off).catchError((_) {});
      _controller.dispose();
    }
    super.dispose();
  }

  Future<void> _initializeCamera(int index) async {
    if (index < 0 || index >= widget.cameras.length) return;
    _selectedCameraIndex = index;

    final ctrl = CameraController(
      widget.cameras[index],
      ResolutionPreset.high,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.jpeg,
    );

    await ctrl.initialize();
    if (!mounted) {
      ctrl.dispose();
      return;
    }

    // Aktifkan continuous autofocus bawaan kamera
    try {
      await ctrl.setFocusMode(FocusMode.auto);
    } catch (_) {}
    try {
      await ctrl.setFlashMode(_flashMode);
    } catch (_) {}

    setState(() {
      _controller = ctrl;
      _controllerReady = true;
    });
  }

  Future<void> _toggleFlash() async {
    if (!_controllerReady) return;
    if (_flashMode == FlashMode.torch) {
      _flashMode = FlashMode.off;
    } else {
      _flashMode = FlashMode.torch;
    }
    try {
      await _controller.setFlashMode(_flashMode);
    } catch (_) {}
    setState(() {});
  }

  Future<void> _switchCamera() async {
    if (widget.cameras.length < 2) return;
    final next = (_selectedCameraIndex + 1) % widget.cameras.length;
    setState(() => _controllerReady = false);
    await _initializeCamera(next);
  }

  // ──────────────────────────────────────────────────────────────────────────
  // TAP-TO-FOCUS
  // Menerima posisi tap dalam koordinat layar (bukan widget lokal).
  // Di sini kita gunakan RenderBox dari context untuk menghitung koordinat
  // relatif yang benar terhadap seluruh body area.
  // ──────────────────────────────────────────────────────────────────────────
  Future<void> _onTapToFocus(TapUpDetails details) async {
    if (!_controllerReady) return;

    // Dapatkan ukuran seluruh area body Scanner
    final RenderBox? box = context.findRenderObject() as RenderBox?;
    if (box == null) return;
    final Size size = box.size;

    // Posisi tap dalam koordinat layar → konversi ke 0.0–1.0
    final Offset local = box.globalToLocal(details.globalPosition);
    final double relX = (local.dx / size.width).clamp(0.0, 1.0);
    final double relY = (local.dy / size.height).clamp(0.0, 1.0);
    final Offset cameraOffset = Offset(relX, relY);

    // Tampilkan fokus ring di posisi tap (dalam koordinat layar global)
    setState(() => _focusPoint = details.globalPosition);
    _focusAnim.forward(from: 0.0);

    // Set fokus & exposure ke titik tersebut
    try {
      // locked dulu agar setFocusPoint diterima hardware
      await _controller.setFocusMode(FocusMode.locked);
      await _controller.setFocusPoint(cameraOffset);
      await _controller.setExposurePoint(cameraOffset);
      // Kembalikan ke auto agar tetap tracking
      await _controller.setFocusMode(FocusMode.auto);
    } catch (_) {
      // Beberapa perangkat tidak support setFocusPoint
    }
  }

  // ── Capture ───────────────────────────────────────────────────────────────
  Future<void> _captureAndProcess() async {
    if (!_controllerReady || _isProcessing) return;

    setState(() {
      _isProcessing = true;
      _result = "Mengambil gambar...";
    });

    try {
      final XFile file = await _controller.takePicture();

      if (!mounted) return;
      final String? editedPath = await Navigator.push<String>(
        context,
        MaterialPageRoute(
          builder: (context) => ImageEditorUI(imagePath: file.path),
        ),
      );

      if (editedPath == null) {
        setState(() {
          _isProcessing = false;
          _result = "Dibatalkan. Ketuk layar untuk fokus.";
        });
        return;
      }

      setState(() => _result = widget.isRegistering
          ? "Mendaftarkan ${widget.userName}..."
          : "Memulai identifikasi...");

      if (widget.isRegistering) {
        await _biometricService.registerFingerprint(
          widget.userName!,
          editedPath,
          onProgress: (s) { if (mounted) setState(() => _result = s); },
        );
        if (mounted) Navigator.pop(context, "Berhasil mendaftarkan '${widget.userName}'!");
      } else {
        final MatchResult mr = await _biometricService.recognizeFingerprint(
          editedPath,
          onProgress: (s) { if (mounted) setState(() => _result = s); },
        );
        if (mounted) Navigator.pop(context, mr);
      }
    } catch (e) {
      if (mounted) setState(() => _result = "Error: $e");
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    if (!_controllerReady) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(child: CircularProgressIndicator(color: Colors.cyan)),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(widget.isRegistering ? 'Registrasi' : 'Identifikasi'),
        backgroundColor: Colors.black87,
        foregroundColor: Colors.white,
      ),
      // ── Seluruh body dibungkus GestureDetector ──────────────────────────
      // translucent: tap-to-focus TETAP DITERIMA walau ada widget di atasnya
      // (tombol flash, capture, dll) yang juga menerima tap masing-masing.
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTapUp: _onTapToFocus,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // ── Layer 1: Camera preview ────────────────────────────────
            SizedBox.expand(
              child: FittedBox(
                fit: BoxFit.cover,
                child: SizedBox(
                  width: 100,
                  height: 100 * _controller.value.aspectRatio,
                  child: CameraPreview(_controller),
                ),
              ),
            ),

            // ── Layer 2: Dark overlay + transparan di tengah ───────────
            IgnorePointer(
              child: ColorFiltered(
                colorFilter: ColorFilter.mode(
                    Colors.black.withOpacity(0.6), BlendMode.srcOut),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Container(
                      decoration: const BoxDecoration(
                        color: Colors.black,
                        backgroundBlendMode: BlendMode.dstOut,
                      ),
                    ),
                    Center(
                      child: Container(
                        width: 220,
                        height: 320,
                        decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // ── Layer 3: Border panduan ────────────────────────────────
            IgnorePointer(
              child: Center(
                child: Container(
                  width: 220,
                  height: 320,
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.cyanAccent, width: 2.5),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.fingerprint, color: Colors.cyanAccent, size: 40),
                        SizedBox(height: 8),
                        Text(
                          "Posisikan Sidik Jari\ndi Sini",
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: Colors.cyanAccent,
                              fontWeight: FontWeight.bold,
                              fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // ── Layer 4: Status text ───────────────────────────────────
            Positioned(
              bottom: 110,
              left: 16,
              right: 16,
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.black87,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _result,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _result.contains("Error")
                          ? Colors.redAccent
                          : _result.contains("✓")
                              ? Colors.greenAccent
                              : Colors.cyanAccent,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),

            // ── Layer 5: Kontrol Flash + Ganti Kamera ─────────────────
            Positioned(
              top: 16,
              right: 16,
              child: Column(
                children: [
                  _circleButton(
                    icon: _flashMode == FlashMode.torch
                        ? Icons.flash_on
                        : Icons.flash_off,
                    color: _flashMode == FlashMode.torch
                        ? Colors.yellowAccent
                        : Colors.white,
                    onTap: _toggleFlash,
                  ),
                  const SizedBox(height: 12),
                  if (widget.cameras.length > 1)
                    _circleButton(
                      icon: Icons.flip_camera_android,
                      color: Colors.white,
                      onTap: _switchCamera,
                    ),
                ],
              ),
            ),

            // ── Layer 6: Tombol capture ────────────────────────────────
            Positioned(
              bottom: 28,
              left: 36,
              right: 36,
              child: ElevatedButton.icon(
                onPressed: _isProcessing ? null : _captureAndProcess,
                icon: const Icon(Icons.fingerprint, size: 26),
                label: Text(
                  widget.isRegistering
                      ? 'Ambil & Daftar'
                      : 'Ambil & Identifikasi',
                  style: const TextStyle(fontSize: 16),
                ),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  backgroundColor: widget.isRegistering
                      ? Colors.orangeAccent
                      : Colors.blueAccent,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30)),
                ),
              ),
            ),

            // ── Layer 7: Fokus ring (animasi) ──────────────────────────
            if (_focusPoint != null)
              Positioned(
                left: _focusPoint!.dx - 35,
                top: _focusPoint!.dy - 35 - (MediaQuery.of(context).padding.top + kToolbarHeight),
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _focusAnim,
                    builder: (_, __) => Opacity(
                      opacity: _focusOpacity.value,
                      child: Transform.scale(
                        scale: _focusScale.value,
                        child: Container(
                          width: 70,
                          height: 70,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                                color: Colors.cyanAccent, width: 2.5),
                          ),
                          child: const Center(
                            child: Icon(Icons.center_focus_strong,
                                color: Colors.cyanAccent, size: 24),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),

            // ── Layer 8: Processing overlay ───────────────────────────
            if (_isProcessing)
              IgnorePointer(
                child: Container(
                  color: Colors.black54,
                  child: const Center(
                    child: CircularProgressIndicator(
                        color: Colors.cyanAccent),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _circleButton({
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration:
            const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
        child: Icon(icon, color: color, size: 22),
      ),
    );
  }
}
