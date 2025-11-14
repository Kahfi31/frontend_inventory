import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'home_page.dart';

class MaterialConsumePage extends StatefulWidget {
  const MaterialConsumePage({super.key});

  @override
  State<MaterialConsumePage> createState() => _MaterialConsumePageState();
}

class _MaterialConsumePageState extends State<MaterialConsumePage> {
  final TextEditingController _qtyController = TextEditingController();
  final TextEditingController _purposeController = TextEditingController();
  final TextEditingController nameController = TextEditingController();
  final TextEditingController noPegawaiController = TextEditingController();

  String selectedUnit = '';
  DateTime? selectedDate;
  String? selectedItem;
  bool isLoading = false;
  bool isProfileLoading = true;
  String? token;
  int? userId; // ✅ Tambahkan ini untuk simpan ID user
  int? selectedItemId; // ✅ Tambahkan ini untuk ID barang

  final String apiConsumeUrl = 'http://10.0.2.2:8003/consume';
  final String apiProfileUrl = 'http://10.0.2.2:8000/users/me';
  final String apiItemsUrl =
      'http://10.0.2.2:8001/items'; // ✅ endpoint ambil daftar barang

  List<Map<String, dynamic>> items = []; // ubah dari List<String> → List<Map>

  @override
  void initState() {
    super.initState();
    _fetchUserData();
    _fetchItems(); // ✅ ambil daftar barang dari API
  }

  // 🔹 Fetch profil user
  Future<void> _fetchUserData() async {
    setState(() => isProfileLoading = true);
    final prefs = await SharedPreferences.getInstance();
    token = prefs.getString('token');

    if (token == null || token!.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text("Token tidak ditemukan, silakan login ulang.")),
        );
      }
      setState(() => isProfileLoading = false);
      return;
    }

    try {
      final response = await http.get(
        Uri.parse(apiProfileUrl),
        headers: {'Authorization': 'Bearer $token'},
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (mounted) {
          setState(() {
            nameController.text = data['nama'] ?? '';
            selectedUnit = data['unit'] ?? '';
            noPegawaiController.text = data['nomor_pegawai'] ?? '';
            userId = data['id']; // ✅ ambil user_id dari response
            isProfileLoading = false;
          });
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content:
                    Text("Gagal mengambil profil (${response.statusCode})")),
          );
          setState(() => isProfileLoading = false);
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Terjadi kesalahan: $e")),
        );
        setState(() => isProfileLoading = false);
      }
    }
  }

  // 🔹 Fetch daftar barang dari server
  Future<void> _fetchItems() async {
    try {
      final response = await http.get(Uri.parse(apiItemsUrl));
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        setState(() {
          items = data.cast<Map<String, dynamic>>();
        });
      }
    } catch (e) {
      debugPrint("Gagal ambil item: $e");
    }
  }

  bool _isProfileComplete() {
    return nameController.text.isNotEmpty &&
        noPegawaiController.text.isNotEmpty &&
        selectedUnit.isNotEmpty;
  }

  Future<void> _pickDate() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2023),
      lastDate: DateTime(2030),
    );

    if (pickedDate != null && mounted) {
      setState(() {
        selectedDate = pickedDate;
      });
    }
  }

  Future<void> _consumeMaterial() async {
    if (selectedItemId == null ||
        _qtyController.text.isEmpty ||
        selectedDate == null ||
        _purposeController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('⚠️ Lengkapi semua data terlebih dahulu!'),
        ),
      );
      return;
    }

    setState(() => isLoading = true);

    try {
      final response = await http.post(
        Uri.parse(apiConsumeUrl),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          "user_id": userId,
          "item_id": selectedItemId,
          "tanggal": DateFormat('yyyy-MM-dd').format(selectedDate!),
          "jumlah": int.tryParse(_qtyController.text) ?? 0,
          "keperluan": _purposeController.text,
        }),
      );

      debugPrint("Response status: ${response.statusCode}");
      debugPrint("Response body: ${response.body}");

      // ✅ FastAPI sekarang mengembalikan 201, bukan 200
      if (response.statusCode == 200 || response.statusCode == 201) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Data pemakaian berhasil dikirim!'),
            backgroundColor: Colors.green,
          ),
        );

        // Bersihkan form
        _qtyController.clear();
        _purposeController.clear();
        selectedDate = null;
        selectedItem = null;
        selectedItemId = null;
        setState(() {});

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const HomePage()),
        );
      } else {
        String errorMessage = '❌ Gagal mengirim data (${response.statusCode})';
        try {
          final body = jsonDecode(response.body);
          if (body is Map && body.containsKey('detail')) {
            errorMessage = '⚠️ ${body['detail']}';
          }
        } catch (_) {}

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(errorMessage)),
        );
      }
    } catch (e) {
      debugPrint('❌ Error kirim data: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('❌ Terjadi kesalahan koneksi')),
      );
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  // Fungsi untuk format nama barang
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

  Widget _buildConsumeForm() {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF1565C0), Color(0xFF42A5F5)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const SizedBox(height: 10),
              const Text(
                "Form Pemakaian ATK",
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 30),

              // 🔹 Card profil
              Card(
                color: Colors.white.withOpacity(0.15),
                elevation: 2,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      _infoTile("Nama Pegawai", nameController.text),
                      _infoTile("No Pegawai", noPegawaiController.text),
                      _infoTile("Unit", selectedUnit),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 25),

              // 🔹 Pilih tanggal (hapus teks "Tanggal:")
              _formInput(
                label: selectedDate == null
                    ? "Pilih Tanggal Pengambilan"
                    : DateFormat('dd MMM yyyy').format(selectedDate!),
                icon: Icons.calendar_today,
                onTap: _pickDate,
              ),
              const SizedBox(height: 18),

              // 🔹 Dropdown Barang dengan format nama
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white54),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    dropdownColor: const Color(0xFF1565C0),
                    hint: const Text(
                      "Pilih Nama Barang",
                      style: TextStyle(color: Colors.white70),
                    ),
                    value: selectedItem,
                    isExpanded: true,
                    icon:
                        const Icon(Icons.arrow_drop_down, color: Colors.white),
                    items: items.map((item) {
                      return DropdownMenuItem<String>(
                        value: item['nama'],
                        child: Text(
                          formatNamaBarang(item['nama']),
                          style: const TextStyle(color: Colors.white),
                        ),
                      );
                    }).toList(),
                    onChanged: (value) {
                      final item = items.firstWhere((i) => i['nama'] == value);
                      setState(() {
                        selectedItem = value;
                        selectedItemId = item['id']; // Simpan ID barang
                      });
                    },
                  ),
                ),
              ),
              const SizedBox(height: 18),

              _formInput(
                label: "Jumlah Pemakaian",
                controller: _qtyController,
                keyboard: TextInputType.number,
              ),
              const SizedBox(height: 18),

              _formInput(
                label: "Keperluan Penggunaan ATK",
                controller: _purposeController,
                maxLines: 3,
              ),

              const SizedBox(height: 30),

              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton.icon(
                  onPressed: isLoading ? null : _consumeMaterial,
                  icon: isLoading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.send, size: 22),
                  label: const Text(
                    "Kirim",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF1565C0),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoTile(String title, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(
              "$title:",
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Expanded(
            flex: 5,
            child: Text(
              value,
              style: const TextStyle(color: Colors.white70),
            ),
          ),
        ],
      ),
    );
  }

  Widget _formInput({
    required String label,
    TextEditingController? controller,
    IconData? icon,
    VoidCallback? onTap,
    TextInputType? keyboard,
    int maxLines = 1,
  }) {
    final isReadOnly = onTap != null;

    return GestureDetector(
      onTap: onTap,
      child: AbsorbPointer(
        absorbing: isReadOnly,
        child: TextField(
          controller: controller,
          keyboardType: keyboard,
          maxLines: maxLines,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            labelText: label,
            labelStyle: const TextStyle(color: Colors.white),
            suffixIcon: icon != null ? Icon(icon, color: Colors.white) : null,
            filled: true,
            fillColor: Colors.white24,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1565C0),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1565C0),
        elevation: 0,
        automaticallyImplyLeading: true,
      ),
      body: isProfileLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.white))
          : _isProfileComplete()
              ? _buildConsumeForm()
              : const Center(
                  child: Text(
                    "Profil Anda belum lengkap",
                    style: TextStyle(color: Colors.white),
                  ),
                ),
    );
  }
}
