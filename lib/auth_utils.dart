import 'package:shared_preferences/shared_preferences.dart';

class AuthUtils {
  /// Cek apakah user adalah admin (khusus unit TER-5)
  static Future<bool> isAdmin() async {
    final prefs = await SharedPreferences.getInstance();
    final unit = prefs.getString('unit') ?? '';
    return unit.toUpperCase() == 'TER-5';
  }

  /// Cek apakah user adalah user biasa (semua selain admin)
  static Future<bool> isUser() async {
    final prefs = await SharedPreferences.getInstance();
    final unit = prefs.getString('unit') ?? '';
    return unit.isEmpty || unit.toUpperCase() != 'TER-5';
  }
}
