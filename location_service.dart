import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

/// خدمة تحديد الموقع الجغرافي
/// مسؤولة عن الحصول على إحداثيات المستخدم وتخزينها محلياً
class LocationService {
  static const String _latKey = 'saved_latitude';
  static const String _lngKey = 'saved_longitude';
  static const String _cityKey = 'saved_city';

  /// التحقق من صلاحيات الموقع
  static Future<bool> checkPermission() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return false;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return false;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      return false;
    }

    return true;
  }

  /// الحصول على الموقع الحالي
  static Future<Position?> getCurrentLocation() async {
    try {
      final hasPermission = await checkPermission();
      if (!hasPermission) return null;

      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 10),
      );

      // حفظ الموقع محلياً
      await saveLocation(
        latitude: position.latitude,
        longitude: position.longitude,
      );

      return position;
    } catch (e) {
      return null;
    }
  }

  /// حفظ الموقع في التخزين المحلي
  static Future<void> saveLocation({
    required double latitude,
    required double longitude,
    String? city,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_latKey, latitude);
    await prefs.setDouble(_lngKey, longitude);
    if (city != null) {
      await prefs.setString(_cityKey, city);
    }
  }

  /// استرجاع الموقع المحفوظ
  static Future<SavedLocation?> getSavedLocation() async {
    final prefs = await SharedPreferences.getInstance();
    final lat = prefs.getDouble(_latKey);
    final lng = prefs.getDouble(_lngKey);
    final city = prefs.getString(_cityKey);

    if (lat != null && lng != null) {
      return SavedLocation(
        latitude: lat,
        longitude: lng,
        city: city,
      );
    }
    return null;
  }

  /// التحقق من وجود موقع محفوظ
  static Future<bool> hasSavedLocation() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.containsKey(_latKey) && prefs.containsKey(_lngKey);
  }

  /// مسح الموقع المحفوظ
  static Future<void> clearSavedLocation() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_latKey);
    await prefs.remove(_lngKey);
    await prefs.remove(_cityKey);
  }

  /// دالة مساعدة للحصول على الموقع (محلي أو حديث)
  static Future<SavedLocation> getLocation() async {
    // أولاً: محاولة الحصول على الموقع الحالي
    final currentPosition = await getCurrentLocation();
    if (currentPosition != null) {
      return SavedLocation(
        latitude: currentPosition.latitude,
        longitude: currentPosition.longitude,
      );
    }

    // ثانياً: استخدام الموقع المحفوظ
    final saved = await getSavedLocation();
    if (saved != null) {
      return saved;
    }

    // ثالثاً: الموقع الافتراضي (مكة المكرمة)
    return const SavedLocation(
      latitude: 21.4225,
      longitude: 39.8262,
      city: 'مكة المكرمة',
    );
  }
}

/// نموذج الموقع المحفوظ
class SavedLocation {
  final double latitude;
  final double longitude;
  final String? city;

  const SavedLocation({
    required this.latitude,
    required this.longitude,
    this.city,
  });

  @override
  String toString() {
    return 'Location($latitude, $longitude${city != null ? ', $city' : ''})';
  }
}
