import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:google_sign_in/google_sign_in.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  String name = "Nama Lengkap";
  String email = "email@domain.com";
  String? avatarPath;
  bool isLoading = false;

  final GoogleSignIn _googleSignIn = GoogleSignIn(scopes: ['email', 'profile']);

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  // 🔹 Ambil data profil dari server
  Future<void> _loadProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token');

    if (token != null) {
      try {
        final response = await http.get(
          Uri.parse('http://10.0.2.2:8000/users/me'),
          headers: {'Authorization': 'Bearer $token'},
        );

        if (response.statusCode == 200) {
          final userData = jsonDecode(response.body);
          setState(() {
            name = userData['nama'] ?? "";
            email = userData['email'] ?? "";
          });

          await prefs.setString('name', name);
          await prefs.setString('email', email);
        } else {
          // fallback ke data lokal
          setState(() {
            name = prefs.getString('name') ?? "";
            email = prefs.getString('email') ?? "email@domain.com";
          });
        }
      } catch (_) {
        setState(() {
          name = prefs.getString('name') ?? "";
          email = prefs.getString('email') ?? "email@domain.com";
        });
      }
    }
  }

  // 🔹 Logout user (akun biasa & Google)
  Future<void> _logout() async {
    setState(() => isLoading = true);

    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token');

    try {
      // Logout ke backend jika ada token
      if (token != null && token.isNotEmpty) {
        final response = await http.post(
          Uri.parse('http://10.0.2.2:8000/logout'),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
        );

        if (response.statusCode != 200) {
          final error = jsonDecode(response.body);
          _showErrorDialog(error['detail'] ?? 'Logout ke server gagal.');
        }
      }

      // Hapus semua data lokal
      await prefs.clear();

      // Logout Google Sign-In
      await _googleSignIn.signOut();

      // Navigasi ke LoginPage
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
    } catch (e) {
      _showErrorDialog('Logout gagal: $e');
    } finally {
      setState(() => isLoading = false);
    }
  }

  void _showErrorDialog(String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Logout Gagal'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Profil"),
        backgroundColor: const Color(0xFF1565C0),
        centerTitle: true,
        elevation: 0,
      ),
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF1565C0), Color(0xFF42A5F5)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              children: [
                const SizedBox(height: 32),
                CircleAvatar(
                  radius: 60,
                  backgroundColor: Colors.white,
                  backgroundImage: avatarPath != null
                      ? FileImage(File(avatarPath!))
                      : const AssetImage('assets/images/avatar.jpg')
                          as ImageProvider,
                ),
                const SizedBox(height: 18),
                Text(
                  (name.isEmpty || name == "Nama Lengkap") ? email : name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  email,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 32),
                Card(
                  color: Colors.white.withOpacity(0.9),
                  margin:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.settings,
                            color: Color(0xFF1565C0)),
                        title: const Text(
                          "Pengaturan Akun",
                          style: TextStyle(
                            color: Color(0xFF1565C0),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        trailing: const Icon(Icons.arrow_forward_ios,
                            color: Color(0xFF1565C0)),
                        onTap: () async {
                          final updated = await Navigator.pushNamed(
                              context, '/account-settings');
                          if (updated == true) {
                            _loadProfile(); // Refresh profil
                          }
                        },
                      ),
                      const Divider(height: 1, thickness: 1),
                      ListTile(
                        leading:
                            const Icon(Icons.logout, color: Colors.redAccent),
                        title: const Text(
                          "Logout",
                          style: TextStyle(
                            color: Colors.redAccent,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        onTap: _logout,
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                const Padding(
                  padding: EdgeInsets.only(bottom: 18),
                  child: Text(
                    "© AeroTech V",
                    style: TextStyle(
                      color: Colors.white54,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (isLoading)
            const Opacity(
              opacity: 0.5,
              child: ModalBarrier(dismissible: false, color: Colors.black),
            ),
          if (isLoading)
            const Center(child: CircularProgressIndicator(color: Colors.white)),
        ],
      ),
    );
  }
}
