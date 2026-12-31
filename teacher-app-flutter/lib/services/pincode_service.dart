import 'dart:convert';
import 'package:http/http.dart' as http;

class PincodeLookupResult {
  final String state;
  final String district;
  final List<String> areas;

  const PincodeLookupResult({
    required this.state,
    required this.district,
    required this.areas,
  });
}

class PincodeService {
  static final RegExp _pinRegex = RegExp(r'^\d{6}$');

  static Future<PincodeLookupResult?> lookup(String rawPincode) async {
    final pin = rawPincode.trim();
    if (!_pinRegex.hasMatch(pin)) return null;

    try {
      final res = await http
          .get(Uri.parse('https://api.postalpincode.in/pincode/$pin'))
          .timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return null;

      final decoded = jsonDecode(res.body);
      if (decoded is! List || decoded.isEmpty) return null;
      final first = decoded.first;
      if (first is! Map || first['Status'] != 'Success') return null;

      final offices = first['PostOffice'];
      if (offices is! List || offices.isEmpty) return null;

      String state = '';
      String district = '';
      final areaSet = <String>{};

      for (final po in offices) {
        if (po is! Map) continue;
        if (state.isEmpty) state = (po['State'] ?? '').toString().trim();
        if (district.isEmpty) district = (po['District'] ?? '').toString().trim();
        final name = (po['Name'] ?? '').toString().trim();
        if (name.isNotEmpty) areaSet.add(name);
      }

      if (state.isEmpty && district.isEmpty && areaSet.isEmpty) return null;
      return PincodeLookupResult(
        state: state,
        district: district,
        areas: areaSet.toList(),
      );
    } catch (_) {
      return null;
    }
  }
}
