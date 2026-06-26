import 'dart:io';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:image_picker/image_picker.dart';
import '../services/biometric_service.dart';
import 'scanner_ui.dart';
import 'users_list_ui.dart';
import 'log_ui.dart';
import 'image_editor_ui.dart';

class HomeUI extends StatefulWidget {
  final List<CameraDescription> cameras;
  const HomeUI({Key? key, required this.cameras}) : super(key: key);

  @override
  State<HomeUI> createState() => _HomeUIState();
}

class _HomeUIState extends State<HomeUI> {
  final BiometricService _biometricService = BiometricService();
  final ImagePicker _picker = ImagePicker();
  bool _isProcessing = false;
  String _progressText = "";

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message, style: const TextStyle(fontWeight: FontWeight.bold))),
    );
  }

  void _showMatchDialog(MatchResult result) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1A1A2E),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              Icon(
                result.isMatch ? Icons.check_circle : Icons.cancel,
                color: result.isMatch ? Colors.greenAccent : Colors.redAccent,
                size: 28,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  result.isMatch ? "Kecocokan Ditemukan!" : "Tidak Dikenal",
                  style: TextStyle(
                    color: result.isMatch ? Colors.greenAccent : Colors.redAccent,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  result.message,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    Expanded(
                      child: Column(
                        children: [
                          const Text("Pindaian:", style: TextStyle(color: Colors.white70)),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.file(File(result.queriedImagePath), height: 120, fit: BoxFit.cover),
                          ),
                        ],
                      ),
                    ),
                    if (result.isMatch && result.matchedImagePath != null) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          children: [
                            const Text("Database:", style: TextStyle(color: Colors.white70)),
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.file(File(result.matchedImagePath!), height: 120, fit: BoxFit.cover),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Tutup", style: TextStyle(color: Colors.cyanAccent)),
            ),
          ],
        );
      },
    );
  }

  Future<void> _openCamera({required bool isRegistering, String? userName}) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ScannerUI(
          cameras: widget.cameras,
          isRegistering: isRegistering,
          userName: userName,
        ),
      ),
    );
    if (result != null) {
      if (result is String) {
        _showMessage(result);
      } else if (result is MatchResult) {
        _showMatchDialog(result);
      }
    }
  }

  /// Galeri → Editor → Identifikasi
  Future<void> _pickGalleryForIdentification() async {
    setState(() {
      _isProcessing = true;
      _progressText = "Membuka galeri...";
    });
    try {
      final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
      if (image != null) {
        // Buka editor untuk crop/rotate
        if (!mounted) return;
        final String? editedPath = await Navigator.push<String>(
          context,
          MaterialPageRoute(builder: (context) => ImageEditorUI(imagePath: image.path)),
        );
        if (editedPath == null) {
          setState(() => _isProcessing = false);
          return;
        }
        final MatchResult matchResult = await _biometricService.recognizeFingerprint(
          editedPath,
          onProgress: (status) {
            setState(() => _progressText = status);
          },
        );
        _showMatchDialog(matchResult);
      }
    } catch (e) {
      _showMessage("Error Galeri: $e");
    } finally {
      setState(() => _isProcessing = false);
    }
  }

  /// Galeri → Editor → Registrasi
  Future<void> _pickGalleryForRegistration(String name) async {
    setState(() {
      _isProcessing = true;
      _progressText = "Membuka galeri...";
    });
    try {
      final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
      if (image != null) {
        // Buka editor untuk crop/rotate
        if (!mounted) return;
        final String? editedPath = await Navigator.push<String>(
          context,
          MaterialPageRoute(builder: (context) => ImageEditorUI(imagePath: image.path)),
        );
        if (editedPath == null) {
          setState(() => _isProcessing = false);
          return;
        }
        await _biometricService.registerFingerprint(
          name,
          editedPath,
          onProgress: (status) {
            setState(() => _progressText = status);
          },
        );
        _showMessage("Berhasil mendaftarkan '$name' via Galeri!");
      }
    } catch (e) {
      _showMessage("Error Registrasi: $e");
    } finally {
      setState(() => _isProcessing = false);
    }
  }

  Future<void> _registerUserDialog() async {
    final TextEditingController nameController = TextEditingController();
    await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("Daftar Sidik Jari Baru"),
          content: TextField(
            controller: nameController,
            decoration: const InputDecoration(hintText: "Masukkan Nama Pengguna"),
          ),
          actionsAlignment: MainAxisAlignment.spaceBetween,
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text("Batal")),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.photo_library, color: Colors.purpleAccent),
                  tooltip: "Dari Galeri",
                  onPressed: () async {
                    Navigator.pop(context);
                    if (nameController.text.isNotEmpty) {
                      await _pickGalleryForRegistration(nameController.text);
                    }
                  },
                ),
                TextButton(
                  onPressed: () {
                    Navigator.pop(context);
                    if (nameController.text.isNotEmpty) {
                      _openCamera(isRegistering: true, userName: nameController.text);
                    }
                  },
                  child: const Text("Kamera", style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Future<void> _identifyOptionsDialog() async {
    await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("Identifikasi Sidik Jari"),
          content: const Text("Pilih metode pemindaian:"),
          actionsAlignment: MainAxisAlignment.spaceEvenly,
          actions: [
            ElevatedButton.icon(
              icon: const Icon(Icons.photo_library),
              label: const Text("Galeri"),
              onPressed: () {
                Navigator.pop(context);
                _pickGalleryForIdentification();
              },
            ),
            ElevatedButton.icon(
              icon: const Icon(Icons.camera_alt),
              label: const Text("Kamera"),
              onPressed: () {
                Navigator.pop(context);
                _openCamera(isRegistering: false);
              },
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0F1A),
      appBar: AppBar(
        title: const Text('FingerAirSnap', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.cyanAccent,
        foregroundColor: Colors.black,
        actions: [
          // Tombol Log Identifikasi
          IconButton(
            icon: const Icon(Icons.history, size: 26),
            tooltip: 'Log Identifikasi',
            onPressed: () {
              Navigator.push(context, MaterialPageRoute(builder: (context) => const LogUI()));
            },
          ),
          // Tombol Daftar Pengguna
          IconButton(
            icon: const Icon(Icons.people_alt, size: 26),
            tooltip: 'Daftar Pengguna',
            onPressed: () {
              Navigator.push(context, MaterialPageRoute(builder: (context) => const UsersListUI()));
            },
          ),
        ],
      ),
      body: Center(
        child: _isProcessing
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const CircularProgressIndicator(color: Colors.cyan),
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Text(
                      _progressText,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.cyanAccent),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.fingerprint, size: 120, color: Colors.cyanAccent),
                  const SizedBox(height: 12),
                  const Text(
                    'Sistem Identifikasi Biometrik',
                    style: TextStyle(color: Colors.white54, fontSize: 13, letterSpacing: 1.2),
                  ),
                  const SizedBox(height: 40),
                  // ── Identifikasi ─────────────────────────────────────────
                  SizedBox(
                    width: 260,
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.search, size: 26),
                      label: const Text("Identifikasi", style: TextStyle(fontSize: 17)),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        backgroundColor: Colors.blueAccent,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                      ),
                      onPressed: _identifyOptionsDialog,
                    ),
                  ),
                  const SizedBox(height: 16),
                  // ── Registrasi ───────────────────────────────────────────
                  SizedBox(
                    width: 260,
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.person_add, size: 26),
                      label: const Text("Registrasi Baru", style: TextStyle(fontSize: 17)),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        backgroundColor: Colors.orangeAccent,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                      ),
                      onPressed: _registerUserDialog,
                    ),
                  ),
                  const SizedBox(height: 16),
                  // ── Log Identifikasi ─────────────────────────────────────
                  SizedBox(
                    width: 260,
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.history, size: 22),
                      label: const Text("Riwayat Identifikasi", style: TextStyle(fontSize: 15)),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        foregroundColor: Colors.cyanAccent,
                        side: const BorderSide(color: Colors.cyanAccent, width: 1.5),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                      ),
                      onPressed: () {
                        Navigator.push(context, MaterialPageRoute(builder: (context) => const LogUI()));
                      },
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
