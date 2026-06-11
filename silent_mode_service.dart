import 'dart:async';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'prayer_times_service.dart';
import 'location_service.dart';
import 'notification_service.dart';

/// خدمة الوضع الصامت (Automated Silence / DND)
/// مسؤولة عن تفعيل وضع عدم الإزعاج تلقائياً حول أوقات الصلاة
class SilentModeService {
  static const MethodChannel _channel = MethodChannel('com.prayer_app/silent_mode');
  
  static Timer? _silenceTimer;
  static bool _isSilentModeActive = false;

  /// تهيئة القناة (Platform Channel)
  static Future<void> initialize() async {
    _channel.setMethodCallHandler(_handleMethodCall);
  }

  /// معالجة استدعاءات المنصة
  static Future<dynamic> _handleMethodCall(MethodCall call) async {
    switch (call.method) {
      case 'onSilentModeChanged':
        _isSilentModeActive = call.arguments as bool;
        break;
    }
  }

  /// بدء إدارة الوضع الصامت التلقائي
  static Future<void> startAutoSilence() async {
    // إيقاف أي مؤقت سابق
    await stopAutoSilence();

    // بدء المراقبة كل دقيقة
    _silenceTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _checkAndToggleSilence(),
    );

    // فحص فوري
    await _checkAndToggleSilence();
  }

  /// التحقق من الوقت وتفعيل/إلغاء الوضع الصامت
  static Future<void> _checkAndToggleSilence() async {
    try {
      final location = await LocationService.getLocation();
      final now = DateTime.now();

      final prayerTimes = PrayerTimesService.calculate(
        latitude: location.latitude,
        longitude: location.longitude,
        date: now,
      );

      // التحقق من كل صلاة
      final prayers = [
        _PrayerWindow(name: 'الفجر', time: prayerTimes.fajr),
        _PrayerWindow(name: 'الظهر', time: prayerTimes.dhuhr),
        _PrayerWindow(name: 'العصر', time: prayerTimes.asr),
        _PrayerWindow(name: 'المغرب', time: prayerTimes.maghrib),
        _PrayerWindow(name: 'العشاء', time: prayerTimes.isha),
      ];

      for (final prayer in prayers) {
        final shouldSilence = _isInSilenceWindow(prayer.time, now);
        
        if (shouldSilence && !_isSilentModeActive) {
          await _activateSilentMode(prayer.name);
        } else if (!shouldSilence && _isSilentModeActive) {
          // التحقق من عدم وجود نافذة صلاة أخرى نشطة
          bool anyOtherActive = false;
          for (final other in prayers) {
            if (other.name != prayer.name && _isInSilenceWindow(other.time, now)) {
              anyOtherActive = true;
              break;
            }
          }
          
          if (!anyOtherActive) {
            await _deactivateSilentMode();
          }
        }
      }
    } catch (e) {
      // تسجيل الخطأ
    }
  }

  /// التحقق من أن الوقت في نافذة الصمت
  /// تفعيل قبل 5 دقائق من الأذان و إلغاء بعد 20 دقيقة
  static bool _isInSilenceWindow(DateTime prayerTime, DateTime now) {
    final silenceStart = prayerTime.subtract(const Duration(minutes: 5));
    final silenceEnd = prayerTime.add(const Duration(minutes: 20));

    return now.isAfter(silenceStart) && now.isBefore(silenceEnd);
  }

  /// تفعيل الوضع الصامت
  static Future<void> _activateSilentMode(String prayerName) async {
    try {
      // محاولة تفعيل وضع عدم الإزعاج عبر النظام
      await _channel.invokeMethod('enableDND');
      
      _isSilentModeActive = true;
      await _saveSilentModeState(true);
      
      // إرسال إشعار
      await NotificationService.sendSilentModeNotification(isActivating: true);
      
    } catch (e) {
      // إذا فشل تفعيل DND، نستخدم الطريقة البديلة
      await _activateAlternativeSilentMode();
    }
  }

  /// إلغاء الوضع الصامت
  static Future<void> _deactivateSilentMode() async {
    try {
      // محاولة إلغاء وضع عدم الإزعاج
      await _channel.invokeMethod('disableDND');
      
      _isSilentModeActive = false;
      await _saveSilentModeState(false);
      
      // إرسال إشعار
      await NotificationService.sendSilentModeNotification(isActivating: false);
      
    } catch (e) {
      await _deactivateAlternativeSilentMode();
    }
  }

  /// الطريقة البديلة لتفعيل الصامت (للموانع التي لا تدعم DND)
  static Future<void> _activateAlternativeSilentMode() async {
    try {
      await _channel.invokeMethod('setRingerMode', {'mode': 'silent'});
      _isSilentModeActive = true;
      await _saveSilentModeState(true);
    } catch (e) {
      // فشل تفعيل الوضع الصامت
    }
  }

  /// الطريقة البديلة لإلغاء الصامت
  static Future<void> _deactivateAlternativeSilentMode() async {
    try {
      await _channel.invokeMethod('setRingerMode', {'mode': 'normal'});
      _isSilentModeActive = false;
      await _saveSilentModeState(false);
    } catch (e) {
      // فشل إلغاء الوضع الصامت
    }
  }

  /// حفظ حالة الوضع الصامت
  static Future<void> _saveSilentModeState(bool isActive) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('silent_mode_active', isActive);
  }

  /// استرجاع حالة الوضع الصامت
  static Future<bool> getSilentModeState() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('silent_mode_active') ?? false;
  }

  /// إيقاف إدارة الوضع الصامت التلقائي
  static Future<void> stopAutoSilence() async {
    _silenceTimer?.cancel();
    _silenceTimer = null;
  }

  /// تفعيل/إلغاء يدوي للوضع الصامت
  static Future<void> toggleSilentMode() async {
    if (_isSilentModeActive) {
      await _deactivateSilentMode();
    } else {
      await _activateSilentMode('يدوي');
    }
  }

  /// التحقق من حالة الوضع الصامت
  static bool get isActive => _isSilentModeActive;
}

/// نموذج نافذة الصلاة
class _PrayerWindow {
  final String name;
  final DateTime time;

  _PrayerWindow({required this.name, required this.time});
}
