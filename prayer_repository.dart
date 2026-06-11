import 'dart:async';
import 'prayer_times_service.dart';
import 'location_service.dart';
import 'notification_service.dart';
import 'silent_mode_service.dart';

/// مستودع إدارة مواقيت الصلاة
/// يربط بين الخدمات المختلفة ويقدم واجهة موحدة
class PrayerRepository {
  static final PrayerRepository _instance = PrayerRepository._internal();
  factory PrayerRepository() => _instance;
  PrayerRepository._internal();

  final StreamController<PrayerTimes> _prayerTimesController =
      StreamController<PrayerTimes>.broadcast();
  
  PrayerTimes? _currentPrayerTimes;
  Timer? _updateTimer;

  /// Stream لمواقيت الصلاة
  Stream<PrayerTimes> get prayerTimesStream => _prayerTimesController.stream;

  /// مواقيت الصلاة الحالية
  PrayerTimes? get currentPrayerTimes => _currentPrayerTimes;

  /// تهيئة المستودع
  Future<void> initialize() async {
    await NotificationService.initialize();
    await SilentModeService.initialize();
    await LocationService.checkPermission();
    
    // بدء تحديث المواقيت
    await startUpdating();
  }

  /// بدء تحديث مواقيت الصلاة تلقائياً
  Future<void> startUpdating() async {
    // تحديث فوري
    await updatePrayerTimes();

    // تحديث كل 30 دقيقة
    _updateTimer?.cancel();
    _updateTimer = Timer.periodic(
      const Duration(minutes: 30),
      (_) => updatePrayerTimes(),
    );

    // بدء مراقبة الإشعارات
    await NotificationService.startPrayerMonitoring();

    // بدء الوضع الصامت التلقائي
    await SilentModeService.startAutoSilence();
  }

  /// تحديث مواقيت الصلاة
  Future<void> updatePrayerTimes() async {
    try {
      final location = await LocationService.getLocation();
      final now = DateTime.now();

      _currentPrayerTimes = PrayerTimesService.calculate(
        latitude: location.latitude,
        longitude: location.longitude,
        date: now,
      );

      _prayerTimesController.add(_currentPrayerTimes!);
    } catch (e) {
      // تسجيل الخطأ
    }
  }

  /// الحصول على مواقيت الصلاة لتاريخ محدد
  Future<PrayerTimes> getPrayerTimesForDate(DateTime date) async {
    final location = await LocationService.getLocation();
    
    return PrayerTimesService.calculate(
      latitude: location.latitude,
      longitude: location.longitude,
      date: date,
    );
  }

  /// إضافة مهمة مرتبطة بالصلاة
  Future<void> addPrayerTask({
    required String taskTitle,
    required String prayerName,
    required int minutesAfterPrayer,
  }) async {
    // حفظ المهمة محلياً
    await _saveTask(taskTitle, prayerName, minutesAfterPrayer);

    // جدولة تذكير
    await _scheduleTaskReminder(taskTitle, prayerName, minutesAfterPrayer);
  }

  /// حفظ المهمة في التخزين المحلي
  Future<void> _saveTask(
    String title,
    String prayerName,
    int minutesAfterPrayer,
  ) async {
    // سيتم تنفيذه في ملف إدارة المهام
  }

  /// جدولة تذكير للمهمة
  Future<void> _scheduleTaskReminder(
    String title,
    String prayerName,
    int minutesAfterPrayer,
  ) async {
    final location = await LocationService.getLocation();
    final now = DateTime.now();

    final prayerTimes = PrayerTimesService.calculate(
      latitude: location.latitude,
      longitude: location.longitude,
      date: now,
    );

    // الحصول على وقت الصلاة المطلوبة
    DateTime? prayerTime;
    switch (prayerName) {
      case 'الفجر':
        prayerTime = prayerTimes.fajr;
        break;
      case 'الظهر':
        prayerTime = prayerTimes.dhuhr;
        break;
      case 'العصر':
        prayerTime = prayerTimes.asr;
        break;
      case 'المغرب':
        prayerTime = prayerTimes.maghrib;
        break;
      case 'العشاء':
        prayerTime = prayerTimes.isha;
        break;
    }

    if (prayerTime != null) {
      final reminderTime = prayerTime.add(Duration(minutes: minutesAfterPrayer));
      
      // حساب المدة المتبقية
      final delay = reminderTime.difference(now);
      if (delay.isNegative) return;

      // جدولة التذكير
      Future.delayed(delay, () async {
        await NotificationService.sendTaskReminder(
          taskTitle: title,
          prayerName: prayerName,
          minutesAfterPrayer: minutesAfterPrayer,
        );
      });
    }
  }

  /// إيقاف التحديث
  Future<void> stopUpdating() async {
    _updateTimer?.cancel();
    await NotificationService.stopPrayerMonitoring();
    await SilentModeService.stopAutoSilence();
  }

  /// التحقق من صلاحية الموقع
  Future<bool> checkLocationPermission() async {
    return await LocationService.checkPermission();
  }

  /// طلب صلاحية الموقع
  Future<bool> requestLocationPermission() async {
    return await LocationService.checkPermission();
  }

  /// الحصول على الموقع الحالي
  Future<SavedLocation> getCurrentLocation() async {
    return await LocationService.getLocation();
  }

  /// تحديث الموقع يدوياً
  Future<void> updateLocation() async {
    final position = await LocationService.getCurrentLocation();
    if (position != null) {
      await updatePrayerTimes();
    }
  }

  /// التنظيف عند الإغلاق
  void dispose() {
    _updateTimer?.cancel();
    _prayerTimesController.close();
  }
}
