import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class StokBarangPage extends StatefulWidget {
  const StokBarangPage({super.key});

  @override
  State<StokBarangPage> createState() => _StokBarangPageState();
}

class _StokBarangPageState extends State<StokBarangPage> {
  bool isLoading = true;
  List<dynamic> stokBarang = [];

  @override
  void initState() {
    super.initState();
    fetchStokBarang();
  }

  Future<void> fetchStokBarang() async {
    try {
      final response = await http.get(
        Uri.parse('http://10.0.2.2:8001/items'),
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          stokBarang = List.from(data);
          isLoading = false;
        });
        _checkLowStockWarning();
      } else {
        setState(() => isLoading = false);
      }
    } catch (e) {
      setState(() => isLoading = false);
    }
  }

  Future<void> updateStock(String sku, int quantity) async {
    final url = Uri.parse('http://10.0.2.2:8001/update-stock');
    final response = await http.post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'sku': sku, 'quantity': quantity}),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      print("Status: ${data['status']}"); // Habis / Hampir Habis / Tersedia
    } else {
      print("Error: ${response.statusCode}");
    }
  }

  // 🔔 Peringatan stok hampir habis dan stok menipis
  void _checkLowStockWarning() {
    const int maxStock = 20000;

    // 🔸 Pisahkan dua kategori: hampir habis dan habis
    final almostEmptyItems = stokBarang.where((item) {
      final qty = item['quantity'] ?? 0;
      if (qty <= 0) return false;
      final percent = (qty / maxStock) * 100;
      return percent > 30 && percent <= 50;
    }).toList();

    final emptyItems = stokBarang.where((item) {
      final qty = item['quantity'] ?? 0;
      final percent = (qty / maxStock) * 100;
      return qty > 0 && percent <= 30;
    }).toList();

    // 🔹 Notifikasi: Hampir habis (30–50%)
    if (almostEmptyItems.isNotEmpty) {
      final itemNames = almostEmptyItems
          .map((e) => _formatNama(e['nama'] ?? 'Tidak diketahui'))
          .join(', ');

      WidgetsBinding.instance.addPostFrameCallback((_) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.orangeAccent,
            duration: const Duration(seconds: 5),
            content: Text(
              '⚠️ Stok hampir habis: $itemNames',
              style: const TextStyle(
                color: Colors.black,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        );
      });
    }

    // 🔴 Notifikasi: Stok sangat menipis (≤30%)
    if (emptyItems.isNotEmpty) {
      final itemNames = emptyItems
          .map((e) => _formatNama(e['nama'] ?? 'Tidak diketahui'))
          .join(', ');

      WidgetsBinding.instance.addPostFrameCallback((_) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.redAccent,
            duration: const Duration(seconds: 6),
            content: Text(
              '🚨 Stok semakin menipis, segera melakukan pembelian: $itemNames',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        );
      });
    }
  }

  String _formatNama(String nama) {
    String lower = nama.toLowerCase().trim();

    // 🔤 Mapping nama agar tampil lebih rapi dan konsisten
    if (lower.contains('dvd_47') || lower.contains('dvd47')) {
      return 'DVD 4,7 GB';
    } else if (lower.contains('dvd_85') || lower.contains('dvd85')) {
      return 'DVD 8,5 GB';
    } else if (lower == 'cd' || lower.contains('cd ')) {
      return 'CD';
    } else if (lower.contains('tinta_printer') ||
        lower.contains('tinta printer')) {
      return 'Tinta Printer';
    } else if (lower.contains('label_cd_dvd') ||
        lower.contains('label cd dvd')) {
      return 'Label CD DVD';
    } else if (lower.contains('clip_260') || lower.contains('clip 260')) {
      return 'Clip 260';
    } else if (lower.contains('clip_280') || lower.contains('clip 280')) {
      return 'Clip 280';
    } else if (lower.contains('hvs_a4') || lower.contains('hvs a4')) {
      return 'Kertas HVS A4';
    } else if (lower.contains('label_amplop') ||
        lower.contains('label amplop')) {
      return 'Label Amplop';
    } else if (lower.contains('amplop')) {
      return 'Amplop';
    } else if (lower.contains('spidol_biru') || lower.contains('spidol biru')) {
      return 'Spidol Biru';
    } else if (lower.contains('spidol_hitam') ||
        lower.contains('spidol hitam')) {
      return 'Spidol Hitam';
    }

    // 🔠 Default fallback: ubah underscore ke spasi & kapitalisasi huruf awal
    String cleaned = nama.replaceAll(RegExp(r'[_&]+'), ' ').trim();
    return cleaned
        .split(' ')
        .map((word) => word.isNotEmpty
            ? '${word[0].toUpperCase()}${word.substring(1).toLowerCase()}'
            : '')
        .join(' ');
  }

  String _getStatusByQuantity(int qty) {
    const int maxStock = 20000;
    if (qty <= 0) return 'Habis';

    final percent = (qty / maxStock) * 100;

    if (percent <= 30) return 'Habis';
    if (percent <= 50) return 'Hampir Habis';
    return 'Tersedia';
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'tersedia':
        return Colors.greenAccent;
      case 'hampir habis':
        return Colors.orangeAccent;
      case 'habis':
        return Colors.redAccent;
      default:
        return Colors.grey;
    }
  }

  IconData _getStatusIcon(String status) {
    switch (status.toLowerCase()) {
      case 'tersedia':
        return Icons.check_circle_rounded;
      case 'hampir habis':
        return Icons.warning_amber_rounded;
      case 'habis':
        return Icons.cancel_rounded;
      default:
        return Icons.help_outline_rounded;
    }
  }

  double _getStockProgress(int qty) {
    const int maxStock = 20000;
    if (qty <= 0) return 0;
    return (qty / maxStock).clamp(0.0, 1.0);
  }

  int _getStockPercentage(int qty) {
    const int maxStock = 20000;
    if (qty <= 0) return 0;
    return ((qty / maxStock) * 100).clamp(0, 100).toInt();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D47A1),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1565C0),
        elevation: 0,
        automaticallyImplyLeading: true,
        title: null,
        centerTitle: false,
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.white))
          : stokBarang.isEmpty
              ? const Center(
                  child: Text(
                    "Belum ada data stok",
                    style: TextStyle(color: Colors.white70, fontSize: 18),
                  ),
                )
              : ListView.builder(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  itemCount: stokBarang.length,
                  itemBuilder: (context, index) {
                    final item = stokBarang[index];
                    final nama = _formatNama(item['nama'] ?? '');
                    final qty = item['quantity'] ?? 0;
                    final status = _getStatusByQuantity(qty);
                    final warna = _getStatusColor(status);
                    final icon = _getStatusIcon(status);
                    final percent = _getStockPercentage(qty);

                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 400),
                      curve: Curves.easeOut,
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        color: Colors.white.withOpacity(0.15),
                        border: Border.all(color: Colors.white24, width: 1),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.25),
                            blurRadius: 8,
                            offset: const Offset(3, 5),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
                          child: ListTile(
                            contentPadding: const EdgeInsets.all(18),
                            leading: CircleAvatar(
                              radius: 28,
                              backgroundColor: warna.withOpacity(0.2),
                              child: Icon(icon, color: warna, size: 30),
                            ),
                            title: Text(
                              nama,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(height: 6),
                                Text(
                                  'Stok: $qty pcs',
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    Icon(icon, size: 18, color: warna),
                                    const SizedBox(width: 6),
                                    Text(
                                      status,
                                      style: TextStyle(
                                        color: warna,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '$percent%',
                                  style: TextStyle(
                                    color: warna.withOpacity(0.9),
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: LinearProgressIndicator(
                                    value: _getStockProgress(qty.toInt()),
                                    color: warna,
                                    backgroundColor: Colors.white24,
                                    minHeight: 6,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
