import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'home_page.dart';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

class InventoryMovementPage extends StatefulWidget {
  const InventoryMovementPage({super.key});

  @override
  State<InventoryMovementPage> createState() => _InventoryMovementPageState();
}

class _InventoryMovementPageState extends State<InventoryMovementPage> {
  final TextEditingController _qtyController = TextEditingController();
  String? selectedJenis;
  int? selectedItemId;
  bool isLoading = false;

  final String baseUrlItem = 'http://10.0.2.2:8001'; // item_service
  final String baseUrlMovement = 'http://10.0.2.2:8002'; // movement_service

  List<Map<String, dynamic>> items = [];

  @override
  void initState() {
    super.initState();
    _fetchItems();
  }

  Future<void> _fetchItems() async {
    try {
      final response = await http.get(Uri.parse('$baseUrlItem/items'));
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        setState(() {
          items = data.cast<Map<String, dynamic>>();
        });
      } else {
        debugPrint("Gagal ambil daftar barang: ${response.statusCode}");
      }
    } catch (e) {
      debugPrint("Error fetch items: $e");
    }
  }

  Future<void> _addNewItem() async {
    final TextEditingController newItemController = TextEditingController();
    XFile? pickedImage;

    await showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: const Text(
            "Tambah Barang Baru",
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          content: StatefulBuilder(
            builder: (context, setStateDialog) {
              return SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: newItemController,
                      decoration: const InputDecoration(
                        labelText: "Nama Barang",
                        hintText: "Contoh: Kertas HVS A4",
                      ),
                    ),
                    const SizedBox(height: 16),
                    GestureDetector(
                      onTap: () async {
                        final picker = ImagePicker();
                        final image =
                            await picker.pickImage(source: ImageSource.gallery);
                        if (image != null) {
                          setStateDialog(() => pickedImage = image);
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.blueAccent),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          children: [
                            if (pickedImage != null)
                              Image.file(
                                File(pickedImage!.path),
                                height: 100,
                                fit: BoxFit.cover,
                              )
                            else
                              const Icon(Icons.add_a_photo,
                                  size: 40, color: Color(0xFF1565C0)),
                            const SizedBox(height: 8),
                            Text(
                              pickedImage != null
                                  ? "Foto dipilih"
                                  : "Pilih Foto Barang",
                              style: const TextStyle(color: Color(0xFF1565C0)),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text("Batal"),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1565C0)),
              onPressed: () async {
                final newName = newItemController.text.trim();
                if (newName.isEmpty) return;

                Navigator.pop(ctx);
                setState(() => isLoading = true);

                try {
                  // ✅ Simpan ke database lewat API
                  final response = await http.post(
                    Uri.parse('$baseUrlItem/items'),
                    headers: {'Content-Type': 'application/json'},
                    body: jsonEncode({"nama": newName, "quantity": 0}),
                  );

                  if (response.statusCode == 200 ||
                      response.statusCode == 201) {
                    final newItem = jsonDecode(response.body);

                    // ✅ Simpan ke SharedPreferences juga (foto disimpan lokal)
                    final prefs = await SharedPreferences.getInstance();
                    final savedItems = prefs.getStringList('customItems') ?? [];

                    final localData = {
                      'id': newItem['id'],
                      'nama': newName,
                      'image': pickedImage?.path ?? '',
                    };

                    savedItems.add(jsonEncode(localData));
                    await prefs.setStringList('customItems', savedItems);

                    // ✅ Update list dropdown biar langsung muncul
                    setState(() {
                      items.add(localData);
                      selectedItemId = newItem['id'];
                    });

                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content:
                            Text('✅ Barang "$newName" berhasil ditambahkan!'),
                        backgroundColor: Colors.green,
                      ),
                    );
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                            '❌ Gagal menambahkan barang (${response.statusCode})'),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('❌ Error: $e')),
                  );
                }

                setState(() => isLoading = false);
              },
              child: const Text("Tambah"),
            ),
          ],
        );
      },
    );
  }

  Future<void> _updateStokBarang(int qty, String jenis) async {
    if (selectedItemId == null) return;

    if (!mounted) return;
    setState(() => isLoading = true);

    try {
      // Kirim ke movement_service
      await _saveMovement(qty, jenis);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '✅ ${jenis == "pemasukan" ? "Item Masuk berhasil ditambahkan" : "Item Keluar berhasil dikurangi"}',
          ),
          backgroundColor: Colors.green,
        ),
      );

      if (!mounted) return;
      setState(() {
        selectedItemId = null;
        selectedJenis = null;
        _qtyController.clear();
        isLoading = false;
      });
    } catch (e) {
      if (mounted) setState(() => isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('❌ Error: $e')),
        );
      }
    }
  }

  Future<void> _saveMovement(int qty, String jenis) async {
    if (selectedItemId == null) return;

    try {
      final selectedItemData =
          items.firstWhere((i) => i['id'] == selectedItemId);
      final namaBarang = selectedItemData['nama'] ?? 'Unknown';

      final body = {
        "nama": namaBarang,
        "quantity": qty,
        "jenis": jenis,
        "item_id": selectedItemId,
      };

      final uri = Uri.parse('$baseUrlMovement/movements/');

      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        await Future.delayed(const Duration(milliseconds: 500));
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const HomePage()),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content:
                Text('⚠️ Gagal menyimpan movement (${response.statusCode})'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    } catch (e) {
      debugPrint('❌ Error kirim movement: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('❌ Error simpan movement: $e')),
      );
    }
  }

  String formatNamaBarang(String nama) {
    final lower = nama.toLowerCase();
    if (lower == 'dvd_47') return 'DVD 4,7 GB';
    if (lower == 'dvd_85') return 'DVD 8,5 GB';
    if (lower == 'tinta_printer') return 'Tinta Printer';
    if (lower == 'label_amplop') return 'Label Amplop';
    if (lower == 'hvs_a4') return 'Kertas HVS A4';
    if (lower == 'clip_260') return 'Clip 260';
    if (lower == 'clip_280') return 'Clip 280';
    if (lower == 'label_cd') return 'Label CD';
    if (lower == 'pocket_cd') return 'Pocket CD';
    if (lower == 'spidol_biru') return 'Spidol Biru';
    if (lower == 'spidol_hitam') return 'Spidol Hitam';
    return nama.replaceAll('_', ' ');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF1565C0),
        elevation: 0,
        automaticallyImplyLeading: true,
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF1565C0), Color(0xFF42A5F5)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              // Dropdown Barang
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white54),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    dropdownColor: const Color(0xFF1565C0),
                    hint: const Text(
                      "Pilih Nama Barang",
                      style: TextStyle(color: Colors.white70),
                    ),
                    value: selectedItemId,
                    isExpanded: true,
                    icon:
                        const Icon(Icons.arrow_drop_down, color: Colors.white),
                    items: [
                      ...items.map((item) {
                        return DropdownMenuItem<int>(
                          value: item['id'],
                          child: Text(
                            formatNamaBarang(item['nama']),
                            style: const TextStyle(color: Colors.white),
                          ),
                        );
                      }).toList(),
                      const DropdownMenuItem<int>(
                        value: -1,
                        child: Row(
                          children: [
                            Icon(Icons.add_circle_outline, color: Colors.white),
                            SizedBox(width: 8),
                            Text("Tambah Barang Baru",
                                style: TextStyle(color: Colors.white)),
                          ],
                        ),
                      ),
                    ],
                    onChanged: (value) {
                      if (value == -1) {
                        _addNewItem();
                      } else {
                        setState(() => selectedItemId = value);
                      }
                    },
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Dropdown Jenis
              DropdownButtonFormField<String>(
                dropdownColor: const Color(0xFF1E88E5),
                decoration: InputDecoration(
                  labelText: "Jenis Transaksi",
                  labelStyle: const TextStyle(color: Colors.white),
                  filled: true,
                  fillColor: Colors.white24,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                items: const [
                  DropdownMenuItem(
                    value: "pemasukan",
                    child: Text("Item Masuk",
                        style: TextStyle(color: Colors.white)),
                  ),
                  DropdownMenuItem(
                    value: "pengeluaran",
                    child: Text("Item Keluar",
                        style: TextStyle(color: Colors.white)),
                  ),
                ],
                onChanged: (value) => setState(() => selectedJenis = value),
              ),
              const SizedBox(height: 20),

              // Input Jumlah
              TextField(
                controller: _qtyController,
                keyboardType: TextInputType.number,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  labelText: "Jumlah Barang",
                  labelStyle: const TextStyle(color: Colors.white),
                  filled: true,
                  fillColor: Colors.white24,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 30),

              // Tombol Simpan
              SizedBox(
                width: double.infinity,
                height: 45,
                child: ElevatedButton.icon(
                  onPressed: isLoading
                      ? null
                      : () {
                          if (selectedItemId == null ||
                              selectedJenis == null ||
                              _qtyController.text.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('⚠️ Lengkapi semua data!'),
                              ),
                            );
                            return;
                          }

                          final qty = int.tryParse(_qtyController.text) ?? 0;
                          _updateStokBarang(qty, selectedJenis!);
                        },
                  icon: isLoading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save_rounded, size: 20),
                  label: const Text(
                    "Simpan",
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF1565C0),
                    padding: const EdgeInsets.symmetric(
                        vertical: 10, horizontal: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(
                          color: Color(0xFF1565C0), width: 1.2),
                    ),
                    elevation: 2,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
