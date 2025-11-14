import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdf/pdf.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:open_filex/open_filex.dart';

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key});

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  bool loading = true;
  bool pdfGenerating = false;

  List<dynamic> materialConsume = [];
  int currentPageMaterial = 1;
  int totalPagesMaterial = 1;
  Map<String, dynamic> monthly = {};
  List<dynamic> forecastData = [];
  int currentPage = 1;
  int totalPages = 1;
  List<dynamic> latestMovements = [];
  DateTime? _materialStartDate; // << di sini
  DateTime? _materialEndDate; // << di sini
  String _startDateText = '';
  String _endDateText = '';
  String _materialStartText = '';
  String _materialEndText = '';
  bool? _isMaterialFilterActive = false;

  final String baseUrlMaterial = 'http://10.0.2.2:8003';
  final String baseUrlMovement = 'http://10.0.2.2:8002';
  final String baseUrlItem = 'http://10.0.2.2:8001';

  @override
  void initState() {
    super.initState();
    _initializeNotifications();
    _loadAll();
  }

  Future<void> _initializeNotifications() async {
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    final InitializationSettings initializationSettings =
        InitializationSettings(
      android: initializationSettingsAndroid,
    );

    await flutterLocalNotificationsPlugin.initialize(initializationSettings);

    // Minta izin notifikasi (Android 13+)
    if (Platform.isAndroid) {
      final status = await Permission.notification.request();
      if (status.isGranted) {
        debugPrint('✅ Notifikasi diizinkan');
      } else {
        debugPrint('❌ Notifikasi ditolak');
      }
    }
  }

  Future<void> _loadAll() async {
    setState(() => loading = true);
    try {
      await Future.wait([
        _fetchMaterialConsume(),
        _fetchMonthlyMovements(),
        _fetchForecastData(),
        _fetchLatestMovements(),
      ]);
    } catch (e) {
      debugPrint('Error load reports: $e');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _fetchMaterialConsume({int page = 1}) async {
    try {
      Uri url;

      // kalau belum isi tanggal → ambil semua data
      if (_startDateText.isEmpty || _endDateText.isEmpty) {
        url = Uri.parse(
            "http://192.168.137.115:8003/reports/material_consume?page=$page");
      } else {
        // ubah format tanggal ke yyyy-MM-dd
        String parseDateToIso(String input) {
          try {
            final formats = [
              DateFormat('dd MMM yyyy', 'id_ID'),
              DateFormat('dd/MM/yyyy'),
              DateFormat('dd-MM-yyyy'),
              DateFormat('yyyy-MM-dd'),
            ];
            for (var f in formats) {
              try {
                return DateFormat('yyyy-MM-dd').format(f.parse(input));
              } catch (_) {}
            }
          } catch (_) {}
          return input;
        }

        final startDateFormatted = parseDateToIso(_startDateText);
        final endDateFormatted = parseDateToIso(_endDateText);

        url = Uri.parse("http://192.168.137.115:8003/reports/material_consume"
            "?start_date=$startDateFormatted&end_date=$endDateFormatted&page=$page");
      }

      final response = await http.get(url);

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);

        // backend bisa kirim list langsung atau pakai key 'data'
        final List<dynamic> data = body is Map && body.containsKey('data')
            ? body['data']
            : (body is List ? body : []);

        setState(() {
          materialConsume = data;
          currentPageMaterial = page;
          totalPagesMaterial = 1; // kalau backend belum ada pagination
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Gagal ambil data: ${response.statusCode}")),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error koneksi: $e")),
      );
    }
  }

  Future<void> _fetchMonthlyMovements() async {
    final resp =
        await http.get(Uri.parse('$baseUrlMovement/reports/monthly_movements'));
    if (resp.statusCode == 200) {
      monthly = jsonDecode(resp.body) as Map<String, dynamic>;
    } else {
      monthly = {};
    }
  }

  Future<void> _fetchLatestMovements({int page = 1}) async {
    // 🔹 Ambil input tanggal dari field
    final start = _startDateText.trim();
    final end = _endDateText.trim();

    // 🔹 Bangun URL dasar
    String url =
        '$baseUrlMovement/reports/latest_movements?page=$page&limit=10';

    // 🔹 Jika user isi tanggal, tambahkan sebagai query param
    if (start.isNotEmpty && end.isNotEmpty) {
      try {
        // Coba parsing agar sesuai format backend (YYYY-MM-DD)
        final DateFormat inputFormat = DateFormat('dd/MM/yyyy');
        final DateFormat outputFormat = DateFormat('yyyy-MM-dd');
        final startFormatted =
            outputFormat.format(inputFormat.parseStrict(start));
        final endFormatted = outputFormat.format(inputFormat.parseStrict(end));

        url += '&start_date=$startFormatted&end_date=$endFormatted';
      } catch (e) {
        debugPrint('⚠️ Format tanggal salah, abaikan filter: $e');
      }
    }

    debugPrint('🔹 Fetching: $url');

    try {
      final resp = await http.get(Uri.parse(url));
      debugPrint('🔹 Status: ${resp.statusCode}');
      debugPrint('🔹 Body: ${resp.body}');

      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);

        // ✅ Sesuaikan struktur response dari backend
        if (data is List) {
          // kalau backend langsung return list
          latestMovements = data;
          currentPage = 1;
          totalPages = 1;
        } else {
          // kalau backend pakai struktur paginasi
          latestMovements = data['data'] ?? [];
          currentPage = data['page'] ?? 1;
          totalPages = data['pages'] ?? 1;
        }
      } else {
        latestMovements = [];
      }
    } catch (e) {
      debugPrint('❌ Error fetch latest movements: $e');
      latestMovements = [];
    }

    if (mounted) setState(() {});
  }

  Future<void> _fetchForecastData() async {
    final resp = await http.get(Uri.parse('$baseUrlItem/forecast'));

    if (resp.statusCode == 200) {
      final decoded = jsonDecode(resp.body);
      // kalau backend return {"data": [...]} → ambil isinya
      if (decoded is Map && decoded.containsKey('data')) {
        forecastData = decoded['data'] as List<dynamic>;
      } else if (decoded is List) {
        // kalau backend langsung return list
        forecastData = decoded;
      } else {
        forecastData = [];
      }
    } else {
      forecastData = [];
    }

    print('✅ Forecast data loaded: ${forecastData.length} items');
  }

  Widget _buildHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: const [
            Icon(Icons.bar_chart, color: Colors.white, size: 28),
            SizedBox(width: 12),
            Text(
              'Laporan & Forecast',
              style: TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        ElevatedButton.icon(
          onPressed: exportPdfMaterialAndMovement,
          icon: const Icon(Icons.picture_as_pdf, size: 16),
          label: const Text('PDF', style: TextStyle(fontSize: 13)),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: Colors.blue[800],
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            elevation: 1,
          ),
        ),
      ],
    );
  }

  Widget _emptyCard(String text) {
    return Card(
      color: Colors.white24,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: Text(text, style: const TextStyle(color: Colors.white70)),
        ),
      ),
    );
  }

  Widget _buildMaterialConsumeCard() {
    // 🔹 Kalau data kosong tampil placeholder
    if (materialConsume.isEmpty) {
      return _emptyCard('📭 Belum ada material consume terbaru');
    }

    // 🔹 Parsing tanggal fleksibel (support banyak format)
    DateTime? _parseFlexibleDate(String? input) {
      if (input == null || input.trim().isEmpty) return null;
      final text = input.trim();

      final formats = [
        'dd/MM/yyyy',
        'dd-MM-yyyy',
        'dd MMM yyyy',
        'dd MMMM yyyy',
        'yyyy-MM-dd',
      ];

      for (var fmt in formats) {
        try {
          return DateFormat(fmt, 'id_ID').parseStrict(text);
        } catch (_) {}
      }

      // fallback untuk format bawaan dari backend (ISO)
      try {
        return DateTime.parse(text);
      } catch (_) {}

      return null;
    }

    // 🔹 Ambil nilai input user
    final start = _parseFlexibleDate(_startDateText);
    final end = _parseFlexibleDate(_endDateText);

    // 🔹 Tentukan apakah filter aktif (ada input tanggal)
    final bool isFilterActive =
        (start != null && end != null) || (start != null || end != null);

    // 🔹 Filter data jika user sudah isi tanggal
    final filteredMaterialConsume = isFilterActive
        ? materialConsume.where((r) {
            final tgl = _parseFlexibleDate(r['tanggal']);
            if (tgl == null) return false;

            if (start != null && end != null) {
              return !tgl.isBefore(start) && !tgl.isAfter(end);
            } else if (start != null) {
              return !tgl.isBefore(start);
            } else if (end != null) {
              return !tgl.isAfter(end);
            }
            return true;
          }).toList()
        : materialConsume; // jika belum isi tanggal, tampil semua

    // 🔹 Format nama barang
    String formatNamaBarang(String nama) {
      final lower = nama.toLowerCase();
      switch (lower) {
        case 'dvd_47':
          return 'DVD 4,7 GB';
        case 'dvd_85':
          return 'DVD 8,5 GB';
        case 'tinta_printer':
          return 'Tinta Printer';
        case 'label_amplop':
          return 'Label Amplop';
        case 'hvs_a4':
          return 'Kertas HVS A4';
        case 'clip_260':
          return 'Clip 260';
        case 'clip_280':
          return 'Clip 280';
        case 'label_cd':
          return 'Label CD';
        case 'pocket_cd':
          return 'Pocket CD';
        case 'spidol_biru':
          return 'Spidol Biru';
        case 'spidol_hitam':
          return 'Spidol Hitam';
        default:
          return nama.replaceAll('_', ' ').trim();
      }
    }

    return Card(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '📦 Historical Material Consume',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            const SizedBox(height: 12),

            // 🔹 Input tanggal manual
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: TextEditingController(text: _startDateText),
                    decoration: const InputDecoration(
                        labelText: "Dari Tanggal (dd/MM/yyyy)"),
                    onChanged: (val) => _startDateText = val,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: TextEditingController(text: _endDateText),
                    decoration: const InputDecoration(
                        labelText: "Sampai Tanggal (dd/MM/yyyy)"),
                    onChanged: (val) => _endDateText = val,
                    onSubmitted: (_) {
                      setState(() {}); // refresh tampilan pas Enter ditekan
                    },
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.search),
                  onPressed: () {
                    setState(() {}); // refresh tampilan pas klik cari
                  },
                ),
              ],
            ),

            const SizedBox(height: 12),

            // 🔹 Tabel hasil filter
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columnSpacing: 24,
                headingRowColor: MaterialStateColor.resolveWith(
                  (states) => Colors.blue.shade100,
                ),
                columns: const [
                  DataColumn(label: Text('Nama Barang')),
                  DataColumn(label: Text('Tanggal')),
                  DataColumn(label: Text('Jumlah')),
                  DataColumn(label: Text('Nama User')),
                ],
                rows: filteredMaterialConsume.map((r) {
                  final nama = formatNamaBarang(r['nama_barang'] ?? '-');
                  final tgl = r['tanggal'] ?? '';
                  String dateText = '-';
                  try {
                    dateText = DateFormat('dd MMM yyyy', 'id_ID')
                        .format(DateTime.parse(tgl));
                  } catch (_) {}
                  final jumlah = r['qty'] ?? r['jumlah'] ?? 0;

                  return DataRow(cells: [
                    DataCell(Text(nama)),
                    DataCell(Text(dateText)),
                    DataCell(Text(
                      '$jumlah',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    )),
                    DataCell(Text(r['nama_user'] ?? '-')),
                  ]);
                }).toList(),
              ),
            ),

            const SizedBox(height: 16),

            // 🔹 Pagination
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text("Halaman:",
                    style: TextStyle(fontWeight: FontWeight.w500)),
                const SizedBox(width: 8),
                DropdownButton<int>(
                  value: currentPageMaterial,
                  items: List.generate(
                    totalPagesMaterial,
                    (i) => DropdownMenuItem(
                      value: i + 1,
                      child: Text('${i + 1}'),
                    ),
                  ),
                  onChanged: (val) {
                    if (val != null) _fetchMaterialConsume(page: val);
                  },
                ),
                const SizedBox(width: 12),
                Text(
                  "Total: ${filteredMaterialConsume.length} data (Page $currentPageMaterial / $totalPagesMaterial)",
                  style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMonthlySummary() {
    if (monthly.isEmpty || !monthly.containsKey('summary_total')) {
      return _emptyCard('Data pergerakan bulanan tidak tersedia');
    }

    final summary = monthly['summary_total'] as List<dynamic>;
    if (summary.isEmpty) return _emptyCard('Data ringkasan bulanan kosong');

    final bulanList = summary.map((e) => e['bulan'].toString()).toList();
    final totalIn =
        summary.map((e) => (e['total_pemasukan'] ?? 0).toDouble()).toList();
    final totalOut =
        summary.map((e) => (e['total_pengeluaran'] ?? 0).toDouble()).toList();

    // Tentukan maxY dengan kelipatan 10.000 agar sumbu rapi
    double maxValue =
        ([...totalIn, ...totalOut].reduce((a, b) => a > b ? a : b));
    double maxY = (maxValue / 10000).ceil() * 10000.0;
    double interval = 10000.0;

    return Card(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('📊 Ringkasan Bulanan',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            const SizedBox(height: 12),
            SizedBox(
              height: 260,
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY: maxY,
                  barTouchData: BarTouchData(enabled: true),
                  titlesData: FlTitlesData(
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 36,
                        getTitlesWidget: (value, _) {
                          final i = value.toInt();
                          if (i >= 0 && i < bulanList.length) {
                            return Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                bulanList[i],
                                style: const TextStyle(fontSize: 10),
                              ),
                            );
                          }
                          return const SizedBox.shrink();
                        },
                      ),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        interval: interval,
                        reservedSize: 50,
                        getTitlesWidget: (value, _) {
                          return Text(
                            NumberFormat('#,##0').format(value.toInt()),
                            style: const TextStyle(fontSize: 10),
                          );
                        },
                      ),
                    ),
                    topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                  ),
                  gridData: FlGridData(
                    show: true,
                    drawHorizontalLine: true,
                    horizontalInterval: interval,
                    getDrawingHorizontalLine: (value) =>
                        FlLine(color: Colors.grey.shade300, strokeWidth: 1),
                  ),
                  borderData: FlBorderData(show: false),
                  barGroups: List.generate(summary.length, (i) {
                    return BarChartGroupData(
                      x: i,
                      barsSpace: 6,
                      barRods: [
                        BarChartRodData(
                            toY: totalIn[i], color: Colors.green, width: 12),
                        BarChartRodData(
                            toY: totalOut[i],
                            color: Colors.redAccent,
                            width: 12),
                      ],
                    );
                  }),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: const [
                _LegendItem(color: Colors.green, label: 'Pemasukan'),
                SizedBox(width: 16),
                _LegendItem(color: Colors.redAccent, label: 'Pengeluaran'),
              ],
            ),
            const SizedBox(height: 16),
            // Tabel ringkasan bulanan
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowColor: MaterialStateColor.resolveWith(
                    (states) => Colors.blue.shade100),
                columns: const [
                  DataColumn(label: Text('Bulan')),
                  DataColumn(label: Text('Total Pemasukan')),
                  DataColumn(label: Text('Total Pengeluaran')),
                ],
                rows: summary.map((r) {
                  return DataRow(cells: [
                    DataCell(Text(r['bulan'] ?? '-')),
                    DataCell(Text((r['total_pemasukan'] ?? 0).toString())),
                    DataCell(Text((r['total_pengeluaran'] ?? 0).toString())),
                  ]);
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLatestMovementsCard() {
    // 🔹 Jika data kosong
    if (latestMovements.isEmpty) {
      return _emptyCard('📭 Belum ada movement terbaru');
    }

    // 🔹 Fungsi bantu: parsing berbagai format tanggal
    DateTime? parseFlexibleDate(String? input) {
      if (input == null || input.trim().isEmpty) return null;
      final text = input.trim();

      final formats = [
        'dd/MM/yyyy',
        'dd-MM-yyyy',
        'dd MMM yyyy',
        'dd MMMM yyyy',
        'yyyy-MM-dd',
      ];

      for (var fmt in formats) {
        try {
          return DateFormat(fmt, 'id_ID').parseStrict(text);
        } catch (_) {}
      }

      try {
        return DateTime.parse(text);
      } catch (_) {}

      return null;
    }

    // 🔹 Ambil input dari user
    final start = parseFlexibleDate(_startDateText);
    final end = parseFlexibleDate(_endDateText);

    // 🔹 Apakah filter aktif?
    final bool isFilterActive =
        (start != null && end != null) || (start != null || end != null);

    // 🔹 Filter data
    final filteredMovements = isFilterActive
        ? latestMovements.where((r) {
            final tgl = parseFlexibleDate(r['tanggal']);
            if (tgl == null) return false;

            if (start != null && end != null) {
              return !tgl.isBefore(start) && !tgl.isAfter(end);
            } else if (start != null) {
              return !tgl.isBefore(start);
            } else if (end != null) {
              return !tgl.isAfter(end);
            }
            return true;
          }).toList()
        : latestMovements; // jika belum diisi, tampil semua

    // 🔹 Format nama barang agar lebih rapi
    String formatNamaBarang(String nama) {
      final lower = nama.toLowerCase();
      switch (lower) {
        case 'dvd_47':
          return 'DVD 4,7 GB';
        case 'dvd_85':
          return 'DVD 8,5 GB';
        case 'tinta_printer':
          return 'Tinta Printer';
        case 'label_amplop':
          return 'Label Amplop';
        case 'hvs_a4':
          return 'Kertas HVS A4';
        case 'clip_260':
          return 'Clip 260';
        case 'clip_280':
          return 'Clip 280';
        case 'label_cd':
          return 'Label CD';
        case 'pocket_cd':
          return 'Pocket CD';
        case 'spidol_biru':
          return 'Spidol Biru';
        case 'spidol_hitam':
          return 'Spidol Hitam';
        default:
          return nama.replaceAll('_', ' ').trim();
      }
    }

    return Card(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '🕒 Historical Movement',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            const SizedBox(height: 12),

            // 🔹 Input tanggal manual
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: TextEditingController(text: _startDateText),
                    decoration: const InputDecoration(
                      labelText: 'Dari Tanggal (dd/MM/yyyy)',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (val) => _startDateText = val.trim(),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: TextEditingController(text: _endDateText),
                    decoration: const InputDecoration(
                      labelText: 'Sampai Tanggal (dd/MM/yyyy)',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (val) => _endDateText = val.trim(),
                    onSubmitted: (_) => setState(() {}), // Enter untuk filter
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.search),
                  onPressed: () => setState(() {}), // Klik 🔍 untuk filter
                ),
              ],
            ),
            const SizedBox(height: 16),

            // 🔹 Tabel data hasil filter
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columnSpacing: 24,
                headingRowColor: MaterialStateColor.resolveWith(
                  (states) => Colors.blue.shade100,
                ),
                columns: const [
                  DataColumn(label: Text('Nama Barang')),
                  DataColumn(label: Text('Jenis')),
                  DataColumn(label: Text('Jumlah')),
                  DataColumn(label: Text('Tanggal')),
                ],
                rows: filteredMovements.map((r) {
                  final nama = formatNamaBarang(r['nama_barang'] ?? '-');
                  String jenis = (r['jenis'] ?? '-').toString().toLowerCase();
                  String jenisLabel = jenis == 'pemasukan'
                      ? 'Item Masuk'
                      : jenis == 'pengeluaran'
                          ? 'Item Keluar'
                          : jenis;

                  final jumlah = r['quantity'] ?? 0;
                  final tgl = r['tanggal'] ?? '';
                  String dateText = '-';
                  try {
                    dateText = DateFormat('dd MMM yyyy', 'id_ID')
                        .format(DateTime.parse(tgl));
                  } catch (_) {}

                  return DataRow(cells: [
                    DataCell(Text(nama)),
                    DataCell(Text(
                      jenisLabel,
                      style: TextStyle(
                        color: jenis == 'pemasukan'
                            ? Colors.green.shade700
                            : Colors.red.shade700,
                        fontWeight: FontWeight.bold,
                      ),
                    )),
                    DataCell(Text('$jumlah')),
                    DataCell(Text(dateText)),
                  ]);
                }).toList(),
              ),
            ),

            const SizedBox(height: 16),

            // 🔹 Pagination
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  "Halaman:",
                  style: TextStyle(fontWeight: FontWeight.w500),
                ),
                const SizedBox(width: 8),
                DropdownButton<int>(
                  value: currentPage,
                  items: List.generate(
                    totalPages,
                    (i) =>
                        DropdownMenuItem(value: i + 1, child: Text('${i + 1}')),
                  ),
                  onChanged: (val) {
                    if (val != null) _fetchLatestMovements(page: val);
                  },
                ),
                const SizedBox(width: 12),
                Text(
                  "Total: ${filteredMovements.length} data (Page $currentPage / $totalPages)",
                  style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildForecastTable() {
    if (forecastData.isEmpty) {
      return _emptyCard('Forecast: Data tidak tersedia');
    }

    String formatNamaForecast(String nama) {
      final lower = nama.toLowerCase();
      if (lower == 'cdr') return 'CD-R';
      if (lower == 'dvd_47') return 'DVD-R 4.7 GB';
      if (lower == 'dvd_85') return 'DVD-R 8.5 GB';
      if (lower == 'tinta_printer') return 'Tinta Printer';
      if (lower == 'amplop') return 'Amplop';
      if (lower == 'label_amplop') return 'Label Amplop';
      if (lower == 'hvs_a4') return 'Kertas A4';
      if (lower == 'clip_260') return 'Clip 260';
      if (lower == 'clip_280') return 'Clip 280';
      if (lower == 'label_cd') return 'Label CD';
      if (lower == 'pocket_cd') return 'Pocket CD';
      if (lower == 'spidol_biru') return 'Spidol Biru';
      if (lower == 'spidol_hitam') return 'Spidol Hitam';
      return nama;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 🔹 Tombol PDF di luar Card
        Align(
          alignment: Alignment.centerRight,
          child: ElevatedButton.icon(
            onPressed: exportPdfForecast,
            icon: const Icon(Icons.picture_as_pdf, size: 16),
            label: const Text('PDF', style: TextStyle(fontSize: 13)),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: Colors.blue[800],
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              elevation: 1,
            ),
          ),
        ),
        const SizedBox(height: 8),

        // 🔹 Card utama berisi judul dan tabel
        Card(
          color: Colors.white,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          elevation: 3,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 🔸 Judul di dalam card
                const Text(
                  'Forecast Perkiraan Stok Habis',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
                const SizedBox(height: 12),

                // 🔸 Tabel Forecast (tampilan lama)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    headingRowColor:
                        MaterialStatePropertyAll(Colors.blue.shade100),
                    columns: const [
                      DataColumn(label: Text('Nama Barang')),
                      DataColumn(label: Text('Stok Sekarang')),
                      DataColumn(label: Text('Rata² Pemakaian')),
                      DataColumn(label: Text('Total Pemakaian 6 Bulan')),
                      DataColumn(label: Text('Stok 6 Bulan Ke Depan')),
                      DataColumn(label: Text('Perkiraan Habis')),
                      DataColumn(label: Text('Status')),
                      DataColumn(label: Text('Saran')),
                    ],
                    rows: forecastData.map((item) {
                      final nama = formatNamaForecast(item['nama'] ?? '-');
                      return DataRow(cells: [
                        DataCell(Text(nama)),
                        DataCell(Text(item['stok_sekarang'].toString())),
                        DataCell(Text(item['rata_pemakaian'].toString())),
                        DataCell(
                            Text(item['total_pengeluaran_6bulan'].toString())),
                        DataCell(Text(item['total_stok_6bulan'].toString())),
                        DataCell(
                            Text(item['perkiraan_habis']?.toString() ?? '-')),
                        DataCell(Text(item['status'] ?? '-')),
                        DataCell(Text(item['saran'] ?? '-')),
                      ]);
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ======================= EXPORT PDF: Material & Movement =======================
  Future<void> exportPdfMaterialAndMovement() async {
    try {
      setState(() => pdfGenerating = true);
      final pdf = pw.Document();

      // 🔹 Helper format nama barang
      String formatNamaBarang(String nama) {
        final lower = nama.toLowerCase().replaceAll('📦', '').trim();
        switch (lower) {
          case 'dvd_47':
            return 'DVD 4,7 GB';
          case 'dvd_85':
            return 'DVD 8,5 GB';
          case 'tinta_printer':
            return 'Tinta Printer';
          case 'label_amplop':
            return 'Label Amplop';
          case 'hvs_a4':
            return 'Kertas HVS A4';
          case 'clip_260':
            return 'Clip 260';
          case 'clip_280':
            return 'Clip 280';
          case 'label_cd':
            return 'Label CD';
          case 'pocket_cd':
            return 'Pocket CD';
          case 'spidol_biru':
            return 'Spidol Biru';
          case 'spidol_hitam':
            return 'Spidol Hitam';
          default:
            return nama.replaceAll('_', ' ').trim();
        }
      }

      // 🔹 Parser tanggal fleksibel
      DateTime? parseFlexibleDate(String? text) {
        if (text == null || text.trim().isEmpty) return null;
        final formats = [
          'dd/MM/yyyy',
          'dd-MM-yyyy',
          'yyyy-MM-dd',
          'dd MMM yyyy',
          'dd MMMM yyyy',
        ];
        for (var fmt in formats) {
          try {
            return DateFormat(fmt, 'id_ID').parseStrict(text.trim());
          } catch (_) {}
        }
        return null;
      }

      // 🔹 Ambil range tanggal dari input user
      final startMaterial = parseFlexibleDate(_materialStartText);
      final endMaterial = parseFlexibleDate(_materialEndText);
      final startMovement = parseFlexibleDate(_startDateText);
      final endMovement = parseFlexibleDate(_endDateText);

      // 🔹 Gunakan range user, atau default ke bulan ini
      final now = DateTime.now();
      final filterStart =
          startMaterial ?? startMovement ?? DateTime(now.year, now.month, 1);
      final filterEnd =
          endMaterial ?? endMovement ?? DateTime(now.year, now.month + 1, 0);

      // ======================= FILTER DATA =======================
      List<dynamic> filteredMaterial = materialConsume.where((r) {
        final tgl = r['tanggal'];
        if (tgl == null || tgl.isEmpty) return false;
        final parsed = DateTime.tryParse(tgl);
        if (parsed == null) return false;
        return !parsed.isBefore(filterStart) && !parsed.isAfter(filterEnd);
      }).toList();

      List<dynamic> filteredMovement = latestMovements.where((r) {
        final tgl = r['tanggal'];
        if (tgl == null || tgl.isEmpty) return false;
        final parsed = DateTime.tryParse(tgl);
        if (parsed == null) return false;
        return !parsed.isBefore(filterStart) && !parsed.isAfter(filterEnd);
      }).toList();

      // ======================= MATERIAL CONSUME =======================
      if (filteredMaterial.isNotEmpty) {
        pdf.addPage(
          pw.MultiPage(
            pageFormat: PdfPageFormat.a4,
            margin: const pw.EdgeInsets.all(20),
            build: (_) => [
              pw.Text(
                'Laporan Material Consume (${DateFormat('dd MMM yyyy', 'id_ID').format(filterStart)} - ${DateFormat('dd MMM yyyy', 'id_ID').format(filterEnd)})',
                style:
                    pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
              ),
              pw.SizedBox(height: 10),
              pw.TableHelper.fromTextArray(
                headers: ['Nama Barang', 'Tanggal', 'Jumlah', 'Nama User'],
                headerStyle: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold, color: PdfColors.white),
                headerDecoration: const pw.BoxDecoration(color: PdfColors.blue),
                cellStyle: const pw.TextStyle(fontSize: 10),
                headerAlignment: pw.Alignment.centerLeft,
                cellAlignment: pw.Alignment.centerLeft,
                columnWidths: {
                  0: const pw.FlexColumnWidth(3),
                  1: const pw.FlexColumnWidth(3),
                  2: const pw.FlexColumnWidth(2),
                  3: const pw.FlexColumnWidth(3),
                },
                data: filteredMaterial.map((r) {
                  final tgl = r['tanggal'] ?? '';
                  final dateText = tgl.isNotEmpty
                      ? DateFormat('dd MMM yyyy')
                          .format(DateTime.tryParse(tgl) ?? DateTime.now())
                      : '-';
                  return [
                    formatNamaBarang(r['nama_barang'] ?? '-'),
                    dateText,
                    r['qty']?.toString() ?? '0',
                    r['nama_user'] ?? '-',
                  ];
                }).toList(),
              ),
            ],
          ),
        );
      }

      // ======================= MOVEMENT BARANG =======================
      if (filteredMovement.isNotEmpty) {
        pdf.addPage(
          pw.MultiPage(
            pageFormat: PdfPageFormat.a4,
            margin: const pw.EdgeInsets.all(20),
            build: (_) => [
              pw.Text(
                'Laporan Movement Barang (${DateFormat('dd MMM yyyy', 'id_ID').format(filterStart)} - ${DateFormat('dd MMM yyyy', 'id_ID').format(filterEnd)})',
                style:
                    pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
              ),
              pw.SizedBox(height: 10),
              pw.TableHelper.fromTextArray(
                headers: ['Nama Barang', 'Jenis', 'Jumlah', 'Tanggal'],
                headerStyle: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold, color: PdfColors.white),
                headerDecoration: const pw.BoxDecoration(color: PdfColors.blue),
                cellStyle: const pw.TextStyle(fontSize: 10),
                headerAlignment: pw.Alignment.centerLeft,
                cellAlignment: pw.Alignment.centerLeft,
                columnWidths: {
                  0: const pw.FlexColumnWidth(3),
                  1: const pw.FlexColumnWidth(2),
                  2: const pw.FlexColumnWidth(2),
                  3: const pw.FlexColumnWidth(3),
                },
                data: filteredMovement.map((r) {
                  final tgl = r['tanggal'] ?? '';
                  final dateText = tgl.isNotEmpty
                      ? DateFormat('dd MMM yyyy')
                          .format(DateTime.tryParse(tgl) ?? DateTime.now())
                      : '-';
                  return [
                    formatNamaBarang(r['nama_barang'] ?? '-'),
                    (r['jenis'] ?? '-').toString().toUpperCase(),
                    r['quantity']?.toString() ?? '0',
                    dateText,
                  ];
                }).toList(),
              ),
            ],
          ),
        );
      }

      // ======================= RINGKASAN BULANAN =======================
      if (monthly.isNotEmpty && monthly.containsKey('summary_total')) {
        final summary = monthly['summary_total'] as List<dynamic>;

        pdf.addPage(
          pw.MultiPage(
            pageFormat: PdfPageFormat.a4,
            margin: const pw.EdgeInsets.all(20),
            build: (_) => [
              pw.Text(
                'Ringkasan Bulanan',
                style: pw.TextStyle(
                  fontSize: 18,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 10),
              pw.TableHelper.fromTextArray(
                headers: ['Bulan', 'Total In', 'Total Out', 'Selisih'],
                headerStyle: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.white,
                ),
                headerDecoration: const pw.BoxDecoration(color: PdfColors.blue),
                cellStyle: const pw.TextStyle(fontSize: 10),
                headerAlignment: pw.Alignment.centerLeft,
                cellAlignment: pw.Alignment.centerLeft,
                data: summary.map((r) {
                  final totalIn =
                      double.tryParse(r['total_pemasukan'].toString()) ?? 0;
                  final totalOut =
                      double.tryParse(r['total_pengeluaran'].toString()) ?? 0;
                  final selisih = totalIn - totalOut;

                  return [
                    r['bulan'] ?? '-',
                    NumberFormat('#,##0').format(totalIn),
                    NumberFormat('#,##0').format(totalOut),
                    NumberFormat('#,##0').format(selisih),
                  ];
                }).toList(),
              ),
            ],
          ),
        );
      }

      // ======================= SIMPAN FILE =======================
      final dir = Directory('/storage/emulated/0/Download');
      if (!await dir.exists()) await dir.create(recursive: true);

      final timestamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
      final filePath =
          '${dir.path}/laporan_material_movement_${DateFormat('ddMMyyyy', 'id_ID').format(filterStart)}-${DateFormat('ddMMyyyy', 'id_ID').format(filterEnd)}_$timestamp.pdf';
      final file = File(filePath);
      await file.writeAsBytes(await pdf.save());

      await flutterLocalNotificationsPlugin.show(
        0,
        'Laporan Tersimpan',
        'PDF berhasil disimpan di: ${dir.path}',
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'download_channel',
            'Download Notifications',
            importance: Importance.high,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
          ),
        ),
      );

      await openPdfWithOpenFilex(filePath);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('✅ PDF tersimpan di: $filePath')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('❌ Gagal ekspor PDF: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => pdfGenerating = false);
    }
  }

// ======================= EXPORT PDF: Forecast =======================
  Future<void> exportPdfForecast() async {
    try {
      setState(() => pdfGenerating = true);
      final doc = pw.Document();

      String formatNamaForecast(String nama) {
        final lower = nama.toLowerCase();
        switch (lower) {
          case 'cdr':
            return 'CD-R';
          case 'dvd_47':
            return 'DVD 4,7 GB';
          case 'dvd_85':
            return 'DVD 8,5 GB';
          case 'tinta_printer':
            return 'Tinta Printer';
          case 'amplop':
            return 'Amplop';
          case 'label_amplop':
            return 'Label Amplop';
          case 'hvs_a4':
            return 'Kertas A4';
          case 'clip_260':
            return 'Clip 260';
          case 'clip_280':
            return 'Clip 280';
          case 'label_cd':
            return 'Label CD';
          case 'pocket_cd':
            return 'Pocket CD';
          case 'spidol_biru':
            return 'Spidol Biru';
          case 'spidol_hitam':
            return 'Spidol Hitam';
          default:
            return nama;
        }
      }

      if (forecastData.isNotEmpty) {
        doc.addPage(
          pw.MultiPage(
            pageFormat: PdfPageFormat.a4,
            build: (_) => [
              pw.Text(
                'Forecast Pemakaian & Pembelian Barang',
                style: pw.TextStyle(
                  fontSize: 18,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 10),
              pw.Table.fromTextArray(
                headers: [
                  'Nama Barang',
                  'Stok Sekarang',
                  'Rata² Pemakaian',
                  'Total Pemakaian 6 Bulan',
                  'Stok 6 Bulan Ke Depan',
                  'Perkiraan Habis',
                  'Status',
                  'Saran',
                ],
                headerStyle: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.white,
                ),
                headerDecoration: const pw.BoxDecoration(color: PdfColors.blue),
                cellStyle: const pw.TextStyle(fontSize: 10),
                cellAlignment: pw.Alignment.centerLeft,
                data: forecastData.map((f) {
                  return [
                    formatNamaForecast(f['nama'] ?? '-'),
                    f['stok_sekarang']?.toString() ?? '0',
                    f['rata_pemakaian']?.toString() ?? '0',
                    f['total_pengeluaran_6bulan']?.toString() ?? '0',
                    f['total_stok_6bulan']?.toString() ?? '0',
                    f['perkiraan_habis']?.toString() ?? '-',
                    f['status'] ?? '-',
                    f['saran'] ?? '-',
                  ];
                }).toList(),
              ),
            ],
          ),
        );
      }

      final dir = Directory('/storage/emulated/0/Download');
      if (!await dir.exists()) await dir.create(recursive: true);
      final timestamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
      final filePath = '${dir.path}/laporan_forecast_$timestamp.pdf';

      final file = File(filePath);
      await file.writeAsBytes(await doc.save());

      await flutterLocalNotificationsPlugin.show(
        1,
        'Forecast Tersimpan',
        'PDF berhasil disimpan di: ${dir.path}',
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'forecast_channel',
            'Forecast Notifications',
            importance: Importance.high,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
          ),
        ),
      );

      await openPdfWithOpenFilex(filePath);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('✅ PDF Forecast tersimpan di: $filePath')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('❌ Gagal ekspor PDF: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => pdfGenerating = false);
    }
  }

  // Helper: buka file via OpenFilex (menghindari FileUriExposedException)
  Future<void> openPdfWithOpenFilex(String filePath) async {
    try {
      final result = await OpenFilex.open(filePath);
      // result.type bisa diperiksa kalau mau tangani kegagalan
      if (result.type != ResultType.done) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                  '❌ Gagal membuka file dengan aplikasi default. Silakan buka manual dari folder Download.'),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Gagal buka PDF via OpenFilex: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('❌ Gagal membuka PDF: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D47A1),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1565C0),
        elevation: 0,
        title: const SizedBox.shrink(),
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator(color: Colors.white))
          : RefreshIndicator(
              onRefresh: _loadAll,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildHeader(),
                      const SizedBox(height: 12),
                      _buildMaterialConsumeCard(),
                      const SizedBox(height: 12),
                      _buildMonthlySummary(),
                      const SizedBox(height: 12),
                      _buildLatestMovementsCard(),
                      const SizedBox(height: 12),
                      _buildForecastTable(),
                      if (pdfGenerating)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: LinearProgressIndicator(),
                        ),
                      const SizedBox(height: 50),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendItem({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(width: 14, height: 14, color: color),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}
