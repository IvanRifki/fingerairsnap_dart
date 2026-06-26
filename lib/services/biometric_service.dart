import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import '../core/ffi_engine.dart';
import '../database/database.dart';

class MatchResult {
  final bool isMatch;
  final String message;
  final String queriedImagePath;
  final String? matchedImagePath;

  MatchResult({
    required this.isMatch,
    required this.message,
    required this.queriedImagePath,
    this.matchedImagePath,
  });
}

class BiometricService {
  final FingerprintEngine _engine = FingerprintEngine();

  // Threshold v6 (SIFT Symmetric Ultra-Precise):
  //   GOOD_MATCH_TARGET=12
  //   threshold=0.40 → butuh minimal ~5 good matches (yang lolos ratio AND symmetric check)
  final double threshold = 0.40;

  Future<MatchResult> recognizeFingerprint(String imagePath,
      {void Function(String)? onProgress}) async {
    onProgress?.call("Mengekstrak fitur SIFT sidik jari...");
    await Future.delayed(const Duration(milliseconds: 100));

    final extractedData = _engine.extractFeatures(imagePath);
    if (extractedData == null) {
      final result = MatchResult(
        isMatch: false,
        message: "Gagal Mengekstrak Fitur (gambar terlalu buram atau gelap)",
        queriedImagePath: imagePath,
      );
      await _saveLog(result);
      return result;
    }

    onProgress?.call(
        "Keypoint terekstrak: ${extractedData.rows} titik fitur. Membaca database...");
    await Future.delayed(const Duration(milliseconds: 100));
    final users = await FingerprintDatabase.instance.readAllUsers();

    if (users.isEmpty) {
      final result = MatchResult(
          isMatch: false,
          message: "Tidak Dikenal (Database Kosong)",
          queriedImagePath: imagePath);
      await _saveLog(result);
      return result;
    }

    onProgress?.call("Membandingkan dengan ${users.length} data terdaftar...");
    await Future.delayed(const Duration(milliseconds: 100));

    double bestScore = 0.0;
    UserModel? bestMatchedUser;
    String bestUserName = '';

    for (int i = 0; i < users.length; i++) {
      var user = users[i];
      onProgress?.call(
          "Mencocokkan dengan '${user.name}' (${i + 1}/${users.length})...");
      await Future.delayed(const Duration(milliseconds: 50));

      final dbData = FingerprintData.fromBytes(user.fingerprintBlob);
      final score = _engine.matchFeatures(extractedData, dbData);

      // Tampilkan skor sementara terbaik
      if (score > bestScore) {
        bestScore = score;
        bestUserName = user.name;
        if (bestScore >= threshold) {
          bestMatchedUser = user;
        }
      }
    }

    onProgress?.call("Skor terbaik: ${(bestScore * 100).toStringAsFixed(1)}% "
        "(${bestScore >= threshold ? '✓ COCOK' : '✗ tidak memenuhi threshold ${(threshold * 100).toStringAsFixed(0)}%'})");
    await Future.delayed(const Duration(milliseconds: 200));

    final MatchResult result;
    if (bestMatchedUser == null) {
      result = MatchResult(
        isMatch: false,
        message:
            "Tidak Dikenal — skor tertinggi: ${(bestScore * 100).toStringAsFixed(1)}% ($bestUserName)",
        queriedImagePath: imagePath,
      );
    } else {
      result = MatchResult(
        isMatch: true,
        message:
            "${bestMatchedUser.name} (Kecocokan: ${(bestScore * 100).toStringAsFixed(1)}%)",
        queriedImagePath: imagePath,
        matchedImagePath: bestMatchedUser.imagePath,
      );
    }

    await _saveLog(result);
    return result;
  }

  Future<void> registerFingerprint(String name, String imagePath,
      {void Function(String)? onProgress}) async {
    onProgress?.call("Mengekstrak pola topologi sidik jari...");
    await Future.delayed(const Duration(milliseconds: 100));

    final extractedData = _engine.extractFeatures(imagePath);
    if (extractedData == null) throw Exception("Gagal mengekstrak sidik jari.");

    onProgress?.call("Menyimpan gambar ke penyimpanan lokal...");
    await Future.delayed(const Duration(milliseconds: 100));

    // Simpan salinan gambar ke direktori aplikasi
    final appDir = await getApplicationDocumentsDirectory();
    final fileName = '${DateTime.now().millisecondsSinceEpoch}_$name.jpg';
    final savedImagePath = p.join(appDir.path, fileName);
    await File(imagePath).copy(savedImagePath);

    onProgress?.call("Menyimpan ke basis data terenkripsi...");
    await Future.delayed(const Duration(milliseconds: 100));

    await FingerprintDatabase.instance.create(
      UserModel(
        name: name,
        fingerprintBlob: extractedData.toBytes(),
        imagePath: savedImagePath,
      ),
    );
  }

  // ── Private helper ──────────────────────────────────────────
  Future<void> _saveLog(MatchResult result) async {
    try {
      await FingerprintDatabase.instance.insertLog(
        IdentificationLog(
          queriedImagePath: result.queriedImagePath,
          isMatch: result.isMatch,
          resultMessage: result.message,
          matchedName: result.isMatch ? result.message.split(' (')[0] : null,
          matchedImagePath: result.matchedImagePath,
          timestamp: DateTime.now(),
        ),
      );
    } catch (_) {
      // Log failure must not interrupt main flow
    }
  }
}
