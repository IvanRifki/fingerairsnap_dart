import 'dart:io';
import 'package:flutter/material.dart';
import '../database/database.dart';

class LogUI extends StatefulWidget {
  const LogUI({Key? key}) : super(key: key);

  @override
  State<LogUI> createState() => _LogUIState();
}

class _LogUIState extends State<LogUI> {
  List<IdentificationLog> _logs = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadLogs();
  }

  Future<void> _loadLogs() async {
    setState(() => _isLoading = true);
    final logs = await FingerprintDatabase.instance.readAllLogs();
    setState(() {
      _logs = logs;
      _isLoading = false;
    });
  }

  Future<void> _clearAllLogs() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Hapus Semua Log"),
        content: const Text("Yakin ingin menghapus seluruh riwayat identifikasi?"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Batal")),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text("Hapus Semua", style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await FingerprintDatabase.instance.clearAllLogs();
      if (mounted) _loadLogs();
    }
  }

  Future<void> _deleteLog(int id) async {
    await FingerprintDatabase.instance.deleteLog(id);
    if (mounted) _loadLogs();
  }

  /// Format timestamp ke format lokal yang mudah dibaca
  String _formatTimestamp(DateTime dt) {
    final d = dt.toLocal();
    return '${_twoDigit(d.day)}/${_twoDigit(d.month)}/${d.year}  ${_twoDigit(d.hour)}:${_twoDigit(d.minute)}:${_twoDigit(d.second)}';
  }

  String _twoDigit(int n) => n.toString().padLeft(2, '0');

  void _showLogDetail(IdentificationLog log) {
    showDialog(
      context: context,
      builder: (context) {
        final queriedFile = File(log.queriedImagePath);
        final matchedFile = log.matchedImagePath != null ? File(log.matchedImagePath!) : null;

        return AlertDialog(
          backgroundColor: const Color(0xFF1A1A2E),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              Icon(
                log.isMatch ? Icons.check_circle : Icons.cancel,
                color: log.isMatch ? Colors.greenAccent : Colors.redAccent,
                size: 28,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  log.isMatch ? 'Cocok Ditemukan' : 'Tidak Dikenal',
                  style: TextStyle(
                    color: log.isMatch ? Colors.greenAccent : Colors.redAccent,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Timestamp
                Row(
                  children: [
                    const Icon(Icons.access_time, color: Colors.white54, size: 14),
                    const SizedBox(width: 6),
                    Text(
                      _formatTimestamp(log.timestamp),
                      style: const TextStyle(color: Colors.white54, fontSize: 12),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Divider(color: Colors.white24),
                const SizedBox(height: 8),

                // Hasil
                Text(
                  log.resultMessage,
                  style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 16),

                // Gambar pindaian
                const Text('Gambar Pindaian:', style: TextStyle(color: Colors.cyanAccent, fontSize: 12)),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: queriedFile.existsSync()
                      ? Image.file(queriedFile, height: 160, width: double.infinity, fit: BoxFit.cover)
                      : _imagePlaceholder(),
                ),

                // Gambar database (jika cocok)
                if (log.isMatch && matchedFile != null) ...[
                  const SizedBox(height: 16),
                  const Text('Gambar Database:', style: TextStyle(color: Colors.cyanAccent, fontSize: 12)),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: matchedFile.existsSync()
                        ? Image.file(matchedFile, height: 160, width: double.infinity, fit: BoxFit.cover)
                        : _imagePlaceholder(),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Tutup", style: TextStyle(color: Colors.cyanAccent)),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                _deleteLog(log.id!);
              },
              child: const Text("Hapus Log", style: TextStyle(color: Colors.redAccent)),
            ),
          ],
        );
      },
    );
  }

  Widget _imagePlaceholder() {
    return Container(
      height: 100,
      width: double.infinity,
      decoration: BoxDecoration(color: Colors.grey[900], borderRadius: BorderRadius.circular(10)),
      child: const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.broken_image, color: Colors.grey, size: 40),
          SizedBox(height: 6),
          Text('Gambar tidak tersedia', style: TextStyle(color: Colors.grey, fontSize: 11)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0F1A),
      appBar: AppBar(
        title: const Text('Log Identifikasi', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.cyanAccent,
        foregroundColor: Colors.black,
        actions: [
          if (_logs.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_sweep),
              tooltip: 'Hapus Semua Log',
              onPressed: _clearAllLogs,
            ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
            onPressed: _loadLogs,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.cyanAccent))
          : _logs.isEmpty
              ? const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.history, size: 80, color: Colors.grey),
                      SizedBox(height: 12),
                      Text(
                        'Belum ada riwayat identifikasi.',
                        style: TextStyle(fontSize: 16, color: Colors.grey),
                      ),
                    ],
                  ),
                )
              : Column(
                  children: [
                    // ── Summary bar ──────────────────────────────────────────
                    Container(
                      color: const Color(0xFF1A1A2E),
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Total: ${_logs.length} sesi', style: const TextStyle(color: Colors.white70, fontSize: 13)),
                          Row(
                            children: [
                              const Icon(Icons.check_circle, color: Colors.greenAccent, size: 16),
                              const SizedBox(width: 4),
                              Text(
                                '${_logs.where((l) => l.isMatch).length} cocok',
                                style: const TextStyle(color: Colors.greenAccent, fontSize: 13),
                              ),
                              const SizedBox(width: 16),
                              const Icon(Icons.cancel, color: Colors.redAccent, size: 16),
                              const SizedBox(width: 4),
                              Text(
                                '${_logs.where((l) => !l.isMatch).length} tidak dikenal',
                                style: const TextStyle(color: Colors.redAccent, fontSize: 13),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1, color: Colors.white12),
                    // ── Log list ─────────────────────────────────────────────
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        itemCount: _logs.length,
                        itemBuilder: (context, index) {
                          final log = _logs[index];
                          final queriedFile = File(log.queriedImagePath);

                          return Card(
                            color: const Color(0xFF1A1A2E),
                            margin: const EdgeInsets.only(bottom: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            elevation: 3,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () => _showLogDetail(log),
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Row(
                                  children: [
                                    // Thumbnail
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: queriedFile.existsSync()
                                          ? Image.file(queriedFile, width: 56, height: 56, fit: BoxFit.cover)
                                          : Container(
                                              width: 56,
                                              height: 56,
                                              color: Colors.grey[850],
                                              child: const Icon(Icons.image_not_supported, color: Colors.grey),
                                            ),
                                    ),
                                    const SizedBox(width: 14),
                                    // Info
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Icon(
                                                log.isMatch ? Icons.check_circle : Icons.cancel,
                                                color: log.isMatch ? Colors.greenAccent : Colors.redAccent,
                                                size: 16,
                                              ),
                                              const SizedBox(width: 6),
                                              Expanded(
                                                child: Text(
                                                  log.resultMessage,
                                                  style: TextStyle(
                                                    color: log.isMatch ? Colors.greenAccent : Colors.redAccent,
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 14,
                                                  ),
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            _formatTimestamp(log.timestamp),
                                            style: const TextStyle(color: Colors.white54, fontSize: 11),
                                          ),
                                          const Text(
                                            'Ketuk untuk detail →',
                                            style: TextStyle(color: Colors.cyanAccent, fontSize: 10),
                                          ),
                                        ],
                                      ),
                                    ),
                                    // Hapus
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
                                      onPressed: () => _deleteLog(log.id!),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
    );
  }
}
