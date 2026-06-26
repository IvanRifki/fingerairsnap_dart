import 'dart:io';
import 'package:flutter/material.dart';
import '../database/database.dart';

class UsersListUI extends StatefulWidget {
  const UsersListUI({Key? key}) : super(key: key);

  @override
  State<UsersListUI> createState() => _UsersListUIState();
}

class _UsersListUIState extends State<UsersListUI> {
  List<UserModel> _users = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  Future<void> _loadUsers() async {
    setState(() => _isLoading = true);
    final users = await FingerprintDatabase.instance.readAllUsers();
    setState(() {
      _users = users;
      _isLoading = false;
    });
  }

  Future<void> _deleteUser(int id, String name) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Hapus Data"),
        content: Text("Yakin ingin menghapus data sidik jari '$name'?"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Batal")),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text("Hapus", style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await FingerprintDatabase.instance.delete(id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Data '$name' berhasil dihapus")));
        _loadUsers();
      }
    }
  }

  /// Tampilkan detail pengguna termasuk gambar fingerprint yang terdaftar
  void _showDetail(UserModel user) {
    showDialog(
      context: context,
      builder: (context) {
        final imageFile = File(user.imagePath);
        final imageExists = imageFile.existsSync();

        return AlertDialog(
          backgroundColor: const Color(0xFF1A1A2E),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              const CircleAvatar(
                backgroundColor: Colors.cyanAccent,
                child: Icon(Icons.fingerprint, color: Colors.black),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  user.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 20,
                  ),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Divider(color: Colors.cyanAccent, thickness: 0.5),
                const SizedBox(height: 12),
                const Text(
                  'Gambar Sidik Jari Terdaftar',
                  style: TextStyle(color: Colors.cyanAccent, fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 12),
                // ── Tampilkan gambar sidik jari ─────────────────────
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: imageExists
                      ? Image.file(
                          imageFile,
                          width: double.infinity,
                          height: 260,
                          fit: BoxFit.cover,
                        )
                      : Container(
                          width: double.infinity,
                          height: 200,
                          decoration: BoxDecoration(
                            color: Colors.grey[900],
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.broken_image, color: Colors.grey, size: 60),
                              SizedBox(height: 8),
                              Text('Gambar tidak tersedia', style: TextStyle(color: Colors.grey)),
                            ],
                          ),
                        ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white10,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.lock, color: Colors.greenAccent, size: 16),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Data biometrik SIFT terenkripsi',
                          style: TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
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
                _deleteUser(user.id!, user.name);
              },
              child: const Text("Hapus", style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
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
        title: const Text('Daftar Sidik Jari', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.cyanAccent,
        foregroundColor: Colors.black,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.cyanAccent))
          : _users.isEmpty
              ? const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.fingerprint, size: 80, color: Colors.grey),
                      SizedBox(height: 12),
                      Text(
                        "Belum ada data sidik jari terdaftar.",
                        style: TextStyle(fontSize: 16, color: Colors.grey),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  itemCount: _users.length,
                  itemBuilder: (context, index) {
                    final user = _users[index];
                    final imageFile = File(user.imagePath);
                    final imageExists = imageFile.existsSync();

                    return Card(
                      color: const Color(0xFF1A1A2E),
                      margin: const EdgeInsets.only(bottom: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      elevation: 4,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => _showDetail(user),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              // ── Thumbnail gambar fingerprint ────────────────
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: imageExists
                                    ? Image.file(
                                        imageFile,
                                        width: 64,
                                        height: 64,
                                        fit: BoxFit.cover,
                                      )
                                    : Container(
                                        width: 64,
                                        height: 64,
                                        color: Colors.grey[850],
                                        child: const Icon(Icons.fingerprint, color: Colors.cyan, size: 36),
                                      ),
                              ),
                              const SizedBox(width: 14),
                              // ── Info ────────────────────────────────────────
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      user.name,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 17,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    const Text(
                                      'Data biometrik SIFT terenkripsi',
                                      style: TextStyle(color: Colors.white54, fontSize: 12),
                                    ),
                                    const SizedBox(height: 4),
                                    const Text(
                                      'Ketuk untuk lihat detail →',
                                      style: TextStyle(color: Colors.cyanAccent, fontSize: 11),
                                    ),
                                  ],
                                ),
                              ),
                              // ── Tombol hapus ────────────────────────────────
                              IconButton(
                                icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                                onPressed: () => _deleteUser(user.id!, user.name),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
