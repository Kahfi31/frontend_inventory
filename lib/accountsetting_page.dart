import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'dart:io';
import 'dart:convert';

class AccountSettingsPage extends StatefulWidget {
  const AccountSettingsPage({super.key});

  @override
  State<AccountSettingsPage> createState() => _AccountSettingsPageState();
}

class _AccountSettingsPageState extends State<AccountSettingsPage> {
  File? _profileImage;
  final TextEditingController nameController = TextEditingController();
  final TextEditingController noPegawaiController = TextEditingController();
  final TextEditingController customUnitController = TextEditingController();

  String selectedUnit = '';
  String email = "";
  bool isLoading = true;

  final FocusNode nameFocus = FocusNode();
  final FocusNode noPegawaiFocus = FocusNode();

  static const labelBaseStyle = TextStyle(
    fontWeight: FontWeight.bold,
    fontSize: 20,
    letterSpacing: 1.1,
  );

  @override
  void initState() {
    super.initState();
    _fetchUserData();
    _loadAvatar();
  }

  Future<void> _loadAvatar() async {
    final prefs = await SharedPreferences.getInstance();
    final avatarPath = prefs.getString('profileImagePath');
    if (avatarPath != null && File(avatarPath).existsSync()) {
      setState(() {
        _profileImage = File(avatarPath);
      });
    }
  }

  Future<void> _fetchUserData() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token');

    if (token == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text("Token tidak ditemukan, silakan login ulang.")),
      );
      setState(() => isLoading = false);
      return;
    }

    try {
      final response = await http.get(
        Uri.parse('http://10.0.2.2:8000/users/me'),
        headers: {'Authorization': 'Bearer $token'},
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          email = data['email'] ?? '';
          nameController.text = data['nama'] ?? '';

          final fetchedUnit = data['unit'] ?? '';
          final unitOptions = [
            'TER-1',
            'TER-2',
            'TER-3',
            'TER-4',
            'TER-5',
            'TER-6',
            'Lainnya'
          ];

          if (unitOptions.contains(fetchedUnit)) {
            selectedUnit = fetchedUnit;
          } else if (fetchedUnit.isNotEmpty) {
            selectedUnit = 'Lainnya';
            customUnitController.text = fetchedUnit;
          }

          noPegawaiController.text = data['nomor_pegawai'] ?? '';
          isLoading = false;
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content:
                  Text("Gagal mengambil data profil (${response.statusCode})")),
        );
        setState(() => isLoading = false);
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Terjadi kesalahan: $e")),
      );
      setState(() => isLoading = false);
    }
  }

  Future<void> _saveProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token');

    if (token == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text("Token tidak ditemukan, silakan login ulang.")),
      );
      return;
    }

    final unitToSave =
        selectedUnit == 'Lainnya' ? customUnitController.text : selectedUnit;

    final body = jsonEncode({
      "nama": nameController.text,
      "unit": unitToSave,
      "nomor_pegawai": noPegawaiController.text,
    });

    try {
      final response = await http.put(
        Uri.parse('http://10.0.2.2:8000/users/me/update'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: body,
      );

      if (response.statusCode == 200) {
        final updatedUser = jsonDecode(response.body);
        setState(() {
          nameController.text = updatedUser['nama'] ?? '';
          selectedUnit = updatedUser['unit'] ?? '';
          noPegawaiController.text = updatedUser['nomor_pegawai'] ?? '';
        });

        await prefs.setString('name', nameController.text);
        await prefs.setString('unit', unitToSave);
        await prefs.setString('noPegawai', noPegawaiController.text);
        if (_profileImage != null) {
          await prefs.setString('profileImagePath', _profileImage!.path);
        }

        await prefs.setString(
          'userProfile',
          jsonEncode({
            "nama": nameController.text,
            "nomor_pegawai": noPegawaiController.text,
            "unit": unitToSave,
          }),
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("✅ Profil berhasil diperbarui")),
          );
          Navigator.pop(context, true);
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content:
                  Text("Gagal menyimpan perubahan (${response.statusCode})")),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Terjadi kesalahan: $e")),
      );
    }
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final pickedFile =
        await picker.pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (pickedFile != null) {
      setState(() {
        _profileImage = File(pickedFile.path);
      });
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('profileImagePath', pickedFile.path);
    }
  }

  InputDecoration _buildInputDecoration({
    required String label,
    required bool isFocused,
  }) {
    return InputDecoration(
      label: Padding(
        padding: const EdgeInsets.only(bottom: 30),
        child: Text(
          label,
          style: labelBaseStyle.copyWith(color: Colors.black87),
        ),
      ),
      floatingLabelBehavior: FloatingLabelBehavior.auto,
      alignLabelWithHint: true,
      filled: true,
      fillColor: Colors.white.withOpacity(0.85),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      contentPadding: const EdgeInsets.symmetric(vertical: 24, horizontal: 18),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<String> unitOptions = [
      'TER-1',
      'TER-2',
      'TER-3',
      'TER-4',
      'TER-5',
      'TER-6',
      'Lainnya',
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text("Pengaturan Akun"),
        backgroundColor: const Color(0xFF1565C0),
        centerTitle: true,
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : Container(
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
                  Center(
                    child: Stack(
                      children: [
                        CircleAvatar(
                          radius: 55,
                          backgroundColor: Colors.white,
                          child: CircleAvatar(
                            radius: 50,
                            backgroundImage: _profileImage != null
                                ? FileImage(_profileImage!) as ImageProvider
                                : const AssetImage('assets/images/avatar.jpg')
                                    as ImageProvider,
                          ),
                        ),
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: InkWell(
                            onTap: _pickImage,
                            child: Container(
                              decoration: const BoxDecoration(
                                color: Colors.blueAccent,
                                shape: BoxShape.circle,
                              ),
                              padding: const EdgeInsets.all(8),
                              child:
                                  const Icon(Icons.edit, color: Colors.white),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 40),

                  TextField(
                    controller: TextEditingController(text: email),
                    readOnly: true,
                    decoration:
                        _buildInputDecoration(label: "Email", isFocused: false),
                    style: const TextStyle(color: Colors.black, fontSize: 18),
                  ),

                  const SizedBox(height: 35),

                  FocusScope(
                    child: Focus(
                      onFocusChange: (_) => setState(() {}),
                      child: TextField(
                        focusNode: nameFocus,
                        controller: nameController,
                        decoration: _buildInputDecoration(
                          label: "Nama Lengkap",
                          isFocused: nameFocus.hasFocus ||
                              nameController.text.isNotEmpty,
                        ),
                        style:
                            const TextStyle(color: Colors.black, fontSize: 18),
                      ),
                    ),
                  ),

                  const SizedBox(height: 35),

                  // 🔹 Dropdown + field "Lainnya" sejajar menyamping
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 1,
                        child: DropdownButtonFormField<String>(
                          value: unitOptions.contains(selectedUnit) &&
                                  selectedUnit.isNotEmpty
                              ? selectedUnit
                              : null,
                          hint: const Text("Pilih Unit"),
                          dropdownColor: Colors.white,
                          style: const TextStyle(
                              color: Colors.black, fontSize: 18),
                          decoration: _buildInputDecoration(
                              label: "Unit", isFocused: false),
                          items: unitOptions
                              .map((unit) => DropdownMenuItem(
                                  value: unit, child: Text(unit)))
                              .toList(),
                          onChanged: (value) {
                            setState(() {
                              selectedUnit = value ?? '';
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      if (selectedUnit == 'Lainnya')
                        Expanded(
                          flex: 1,
                          child: TextField(
                            controller: customUnitController,
                            decoration: InputDecoration(
                              hintText: 'Masukkan Unit Manual',
                              filled: true,
                              fillColor: Colors.white.withOpacity(0.85),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                  vertical: 24, horizontal: 18),
                            ),
                            style: const TextStyle(
                                color: Colors.black, fontSize: 18),
                          ),
                        ),
                    ],
                  ),

                  const SizedBox(height: 35),

                  FocusScope(
                    child: Focus(
                      onFocusChange: (_) => setState(() {}),
                      child: TextField(
                        focusNode: noPegawaiFocus,
                        controller: noPegawaiController,
                        keyboardType: TextInputType.number,
                        decoration: _buildInputDecoration(
                          label: "No Pegawai",
                          isFocused: noPegawaiFocus.hasFocus ||
                              noPegawaiController.text.isNotEmpty,
                        ),
                        style:
                            const TextStyle(color: Colors.black, fontSize: 18),
                      ),
                    ),
                  ),

                  const SizedBox(height: 45),

                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1565C0),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: _saveProfile,
                      child: const Text(
                        "Simpan",
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.1,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
