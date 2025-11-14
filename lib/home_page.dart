import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'profil_page.dart';
import 'stokbarang_page.dart';
import 'inventorymovement_page.dart';
import 'materialconsume_page.dart';
import 'repots_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String name = "Nama Lengkap";
  String email = "email@domain.com";
  String? avatarPath;
  String? unit;

  final List<Map<String, String>> inventories = const [
    {'name': 'CD', 'image': 'assets/images/CD.png'},
    {'name': 'DVD 4,7 GB', 'image': 'assets/images/DVD_47.png'},
    {'name': 'DVD 8,5 GB', 'image': 'assets/images/DVD_85.png'},
    {'name': 'Label CD', 'image': 'assets/images/label_CD.png'},
    {'name': 'Pocket CD', 'image': 'assets/images/pocket_CD.jpeg'},
    {'name': 'Amplop', 'image': 'assets/images/label_amplop.jpg'},
    {'name': 'Clip 260', 'image': 'assets/images/clip260.jpeg'},
    {'name': 'Clip 280', 'image': 'assets/images/clip280.jpg'},
    {'name': 'HVS A4', 'image': 'assets/images/HVS_A4.png'},
    {'name': 'Label Amplop', 'image': 'assets/images/label.jpg'},
    {'name': 'Tinta Printer', 'image': 'assets/images/tinta_printer.jpg'},
    {'name': 'Spidol Biru', 'image': 'assets/images/spidol_biru.jpeg'},
    {'name': 'Spidol Hitam', 'image': 'assets/images/spidol_hitam.jpg'},
    {'name': 'Isi Staples Besar', 'image': 'assets/images/staples_besar.jpg'},
    {'name': 'Isi Staples Kecil', 'image': 'assets/images/staples_kecil.jpg'}
  ];

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  // ✅ Gabungan: ambil dari server, simpan ke lokal, fallback kalau gagal
  Future<void> _loadProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token');
    final localAvatar = prefs.getString('profileImagePath');

    try {
      if (token != null) {
        final response = await http.get(
          Uri.parse('http://10.0.2.2:8000/users/me'),
          headers: {'Authorization': 'Bearer $token'},
        );

        if (response.statusCode == 200) {
          final userData = jsonDecode(response.body);

          // ambil data dari server
          final fetchedName = userData['nama'] ?? "";
          final fetchedEmail = userData['email'] ?? "";
          final fetchedUnit = userData['unit'] ?? "";

          // simpan ke lokal biar cepat diakses nanti
          await prefs.setString('name', fetchedName);
          await prefs.setString('email', fetchedEmail);
          await prefs.setString('unit', fetchedUnit);

          setState(() {
            name = fetchedName.isNotEmpty ? fetchedName : "Nama Lengkap";
            email = fetchedEmail.isNotEmpty ? fetchedEmail : "email@domain.com";
            unit = fetchedUnit;
            avatarPath = localAvatar;
          });
          return;
        }
      }

      // fallback ke data lokal
      setState(() {
        name = prefs.getString('name') ?? "Nama Lengkap";
        email = prefs.getString('email') ?? "email@domain.com";
        unit = prefs.getString('unit');
        avatarPath = localAvatar;
      });
    } catch (e) {
      // kalau error jaringan, fallback ke lokal
      setState(() {
        name = prefs.getString('name') ?? "Nama Lengkap";
        email = prefs.getString('email') ?? "email@domain.com";
        unit = prefs.getString('unit');
        avatarPath = localAvatar;
      });
    }

    print("🟢 UNIT TERDETEKSI: $unit");
  }

  void _openProfile() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ProfilePage()),
    );
    _loadProfile(); // refresh setelah kembali
  }

  void _navigateWithSlide(Widget page) {
    Navigator.push(
      context,
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 400),
        pageBuilder: (context, animation, secondaryAnimation) => page,
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          const begin = Offset(1.0, 0.0);
          const end = Offset.zero;
          const curve = Curves.easeOutCubic;

          final tween =
              Tween(begin: begin, end: end).chain(CurveTween(curve: curve));

          return SlideTransition(
            position: animation.drive(tween),
            child: child,
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = unit?.toUpperCase() == "TER-5";

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF1565C0),
        title: const Text('TER-5 Inventory'),
        centerTitle: true,
        elevation: 0,
        leading: Builder(
          builder: (context) => IconButton(
            icon: const Icon(Icons.menu, size: 28),
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ),
      ),
      drawer: Drawer(
        child: Container(
          color: Colors.white,
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              DrawerHeader(
                decoration: const BoxDecoration(color: Color(0xFF1565C0)),
                margin: EdgeInsets.zero,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: InkWell(
                  onTap: _openProfile,
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: Colors.white,
                        radius: 28,
                        child: CircleAvatar(
                          radius: 24,
                          backgroundImage: avatarPath != null &&
                                  File(avatarPath!).existsSync()
                              ? FileImage(File(avatarPath!))
                              : const AssetImage('assets/images/avatar.jpg')
                                  as ImageProvider,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              isAdmin ? 'Admin (TER-5)' : 'User',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // 🔹 Menu umum
              ListTile(
                leading: const Icon(Icons.home, color: Color(0xFF1565C0)),
                title: const Text('Home'),
                onTap: () => Navigator.pop(context),
              ),
              ListTile(
                leading:
                    const Icon(Icons.inventory_2, color: Color(0xFF1565C0)),
                title: const Text('Stok Barang'),
                onTap: () {
                  Navigator.pop(context);
                  _navigateWithSlide(const StokBarangPage());
                },
              ),
              ListTile(
                leading:
                    const Icon(Icons.shopping_cart, color: Color(0xFF1565C0)),
                title: const Text('Material Consume'),
                onTap: () {
                  Navigator.pop(context);
                  _navigateWithSlide(const MaterialConsumePage());
                },
              ),

              // 🔹 Menu khusus admin
              if (isAdmin)
                ListTile(
                  leading: const Icon(Icons.compare_arrows,
                      color: Color(0xFF1565C0)),
                  title: const Text('Inventory Movement'),
                  onTap: () {
                    Navigator.pop(context);
                    _navigateWithSlide(const InventoryMovementPage());
                  },
                ),
              if (isAdmin)
                ListTile(
                  leading:
                      const Icon(Icons.bar_chart, color: Color(0xFF1565C0)),
                  title: const Text('Laporan & Grafik'),
                  onTap: () {
                    Navigator.pop(context);
                    _navigateWithSlide(const ReportsPage());
                  },
                ),
            ],
          ),
        ),
      ),

      // 🔹 Body tetap sama
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF1565C0), Color(0xFF42A5F5)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.18),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.white.withOpacity(0.3)),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black26,
                    blurRadius: 12,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              child: const Column(
                children: [
                  Text(
                    'Selamat datang di TER-5',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: 12),
                  Text(
                    'TER 5 adalah divisi yang mengurusi bagian manual pesawat. Berikut beberapa inventory yang tersedia:',
                    style: TextStyle(color: Colors.white, fontSize: 16),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: inventories.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: 0.95,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
              ),
              itemBuilder: (context, index) {
                final item = inventories[index];
                return Container(
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.85),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black12,
                        blurRadius: 10,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircleAvatar(
                        backgroundColor:
                            const Color(0xFF1565C0).withOpacity(0.15),
                        radius: 32,
                        backgroundImage: AssetImage(item['image']!),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        item['name']!,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: Color(0xFF1565C0),
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
