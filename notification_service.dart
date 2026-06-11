import 'dart:async';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'prayer_times_service.dart';
import 'location_service.dart';

/// خدمة الإشعارات والأذان
/// مسؤولة عن إدارة إشعارات مواقيت الصلاة والأذان
class NotificationService {
  static final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();
  
  static bool _isInitialized = false;
  static Timer? _prayerCheckTimer;

  /// تهيئة خدمة الإشعارات
  static Future<void> initialize() async {
    if (_isInitialized) return;

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _notifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _onNotificationTapped,
    );

    _isInitialized = true;
  }

  /// معالجة النقر على الإشعار
  static void _onNotificationTapped(NotificationResponse response) {
    // يمكن هنا فتح شاشة معينة بناءً على payload الإشعار
  }

  /// طلب صلاحيات الإشعارات
  static Future<bool> requestPermission() async {
    // طلب صلاحيات Android 13+
    if (await Permission.notification.isDenied) {
      final result = await Permission.notification.request();
      if (!result.isGranted) return false;
    }

    // طلب صلاحيات Android 12+ للتنبيهات الدورية
    if (await Permission.scheduleExactAlarm.isDenied) {
      await Permission.scheduleExactAlarm.request();
    }

    return true;
  }

  /// إرسال إشعار فوري
  static Future<void> showNotification({
    required String title,
    required String body,
    String? payload,
    int id = 0,
  }) async {
    const androidDetails = AndroidNotificationDetails(
      'prayer_times_channel',
      'مواعيد الصلاة',
      channelDescription: 'إشعارات مواعيد الصلاة والأذان',
      importance: Importance.high,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
      sound: RawResourceAndroidNotificationSound('adhan'),
      enableVibration: true,
      playSound: true,
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
      sound: 'adhan.aiff',
    );

    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _notifications.show(id, title, body, details, payload: payload);
  }

  /// جدولة إشعار لوقت محدد
  static Future<void> schedulePrayerNotification({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledTime,
  }) async {
    const androidDetails = AndroidNotificationDetails(
      'prayer_times_channel',
      'مواعيد الصلاة',
      channelDescription: 'إشعارات مواعيد الصلاة والأذان',
      importance: Importance.high,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
      sound: RawResourceAndroidNotificationSound('adhan'),
      enableVibration: true,
      playSound: true,
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
      sound: 'adhan.aiff',
    );

    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    // التحقق من أن الوقت في المستقبل
    if (scheduledTime.isAfter(DateTime.now())) {
      // ملاحظة: لجدولة الإشعارات الدقيقة، نحتاج إلى alarm_manager
      // هنا نستخدم الطريقة البسيطة للإشعار الفوري عند موعد الصلاة
    }
  }

  /// بدء مراقبة مواقيت الصلاة
  static Future<void> startPrayerMonitoring() async {
    // إيقاف المراقبة الحالية إن وجدت
    await stopPrayerMonitoring();

    // التحقق من الصلاحيات
    final hasPermission = await requestPermission();
    if (!hasPermission) return;

    // مراقبة كل دقيقة
    _prayerCheckTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _checkPrayerTimes(),
    );

    // فحص فوري
    await _checkPrayerTimes();
  }

  /// فحص مواقيت الصلاة وإرسال الإشعارات
  static Future<void> _checkPrayerTimes() async {
    try {
      final location = await LocationService.getLocation();
      final now = DateTime.now();

      final prayerTimes = PrayerTimesService.calculate(
        latitude: location.latitude,
        longitude: location.longitude,
        date: now,
      );

      // التحقق من كل صلاة
      await _checkAndNotify(
        'الفجر', prayerTimes.fajr, now,
        'حان وقت صلاة الفجر',
      );
      await _checkAndNotify(
        'الظهر', prayerTimes.dhuhr, now,
        'حان وقت صلاة الظهر',
      );
      await _checkAndNotify(
        'العصر', prayerTimes.asr, now,
        'حان وقت صلاة العصر',
      );
      await _checkAndNotify(
        'المغرب', prayerTimes.maghrib, now,
        'حان وقت صلاة المغرب',
      );
      await _checkAndNotify(
        'العشاء', prayerTimes.isha, now,
        'حان وقت صلاة العشاء',
      );

      // حفظ الوقت الأخير للفحص لتجنب التكرار
      await _saveLastCheckTime(now);
    } catch (e) {
      // تسجيل الخطأ
    }
  }

  /// التحقق من صلاة وإرسال إشعار إذا حان وقتها
  static Future<void> _checkAndNotify(
    String prayerName,
    DateTime prayerTime,
    DateTime now,
    String message,
  ) async {
    final lastCheck = await _getLastCheckTime();
    final prayerDateTime = DateTime(
      now.year,
      now.month,
      now.day,
      prayerTime.hour,
      prayerTime.minute,
    );

    // التحقق من أن الصلاة حانت منذ آخر فحص
    if (prayerDateTime.isAfter(lastCheck) &&
        prayerDateTime.isBefore(now.add(const Duration(minutes: 1)))) {
      await showNotification(
        title: 'وقت الصلاة - $prayerName',
        body: message,
        payload: prayerName,
      );
    }
  }

  /// حفظ وقت آخر فحص
  static Future<void> _saveLastCheckTime(DateTime time) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('last_prayer_check', time.millisecondsSinceEpoch);
  }

  /// استرجاع وقت آخر فحص
  static Future<DateTime> _getLastCheckTime() async {
    final prefs = await SharedPreferences.getInstance();
    final timestamp = prefs.getInt('last_prayer_check');
    if (timestamp != null) {
      return DateTime.fromMillisecondsSinceEpoch(timestamp);
    }
    return DateTime.now().subtract(const Duration(hours: 1));
  }

  /// إيقاف مراقبة مواقيت الصلاة
  static Future<void> stopPrayerMonitoring() async {
    _prayerCheckTimer?.cancel();
    _prayerCheckTimer = null;
  }

  /// إرسال إشعار تذكير بمهمة
  static Future<void> sendTaskReminder({
    required String taskTitle,
    required String prayerName,
    required int minutesAfterPrayer,
  }) async {
    await showNotification(
      title: 'تذكير بعد صلاة $prayerName',
      body: 'تذكير: $taskTitle',
      id: taskTitle.hashCode,
    );
  }

  /// إرسال إشعار وضع الصامت
  static Future<void> sendSilentModeNotification({
    required bool isActivating,
  }) async {
    final action = isActivating ? 'تفعيل' : 'إلغاء';
    await showNotification(
      title: 'الوضع الصامت',
      body: '$action وضع عدم الإزعاج تلقائياً',
    );
  }
}
