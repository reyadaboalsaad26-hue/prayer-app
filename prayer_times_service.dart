import 'dart:math';

/// خدمة حساب مواقيت الصلاة بناءً على الإحداثيات الجغرافية
/// تستخدم الخوارزمية الفلكية المعتمدة لحساب أوقات الصلاة بدقة عالية
class PrayerTimesService {
  // ثوابت الحساب الفلكي
  static const double _earthRadius = 6371009; // نصف قطر الأرض بالمتر
  static const double _sunDeclinationOffset = 23.44;
  static const double _deg2Rad = pi / 180.0;
  static const double _rad2Deg = 180.0 / pi;

  /// حساب جميع مواقيت الصلاة لموقع وتاريخ محدد
  /// [latitude] خط العرض (الشمال موجب)
  /// [longitude] خط الطول (الشرق موجب)
  /// [date] التاريخ المراد حساب المواعيد له
  /// [calculationMethod] طريقة الحساب (ال Московскому، مجمع الفقه الإسلامي، إلخ)
  /// [asrJuristic] مذهب حساب العصر (الشافعي = 1، الحنبلي = 2)
  static PrayerTimes calculate({
    required double latitude,
    required double longitude,
    required DateTime date,
    CalculationMethod calculationMethod = CalculationMethod.muslimWorldLeague,
    AsrJuristic asrJuristic = AsrJuristic.shafii,
  }) {
    final julianDate = _dateToJulianDate(date);
    final solarCoords = _solarCoordinates(julianDate);

    // حساب زاوية الميل الشمسي
    final declination = solarCoords.declination;

    // حساب وقت الظهر (الظهيرة الشمسية)
    final midDay = _computeMidDay(
      _equationOfTime(solarCoords.julianDay),
      longitude,
    );

    // حساب وقت العصر
    final asrTime = _computeAsr(
      asrJuristic == AsrJuristic.shafii ? 1 : 2,
      declination,
      midDay,
    );

    // حساب أوقات الشروق والغروب
    final sunriseTime = _computeSunriseTime(
      calculationMethod.angle,
      declination,
      midDay,
      latitude,
    );

    final sunsetTime = _computeSunsetTime(
      calculationMethod.angle,
      declination,
      midDay,
      latitude,
    );

    // حساب أوقات الفجر والمغرب والعشاء
    final fajrTime = _computeFajrTime(
      calculationMethod.fajrAngle,
      declination,
      midDay,
      latitude,
    );

    final maghribTime = _computeMaghribTime(
      calculationMethod.maghribAngle,
      declination,
      midDay,
      latitude,
    );

    final ishaTime = _computeIshaTime(
      calculationMethod.ishaAngle,
      declination,
      midDay,
      latitude,
    );

    // حساب وقت الإشراق (الشروق)
    final sunrise = _computeSunriseTime(
      -0.833, // زاوية الشمس تحت الأفق للشروق
      declination,
      midDay,
      latitude,
    );

    return PrayerTimes(
      fajr: _minutesToTime(fajrTime),
      sunrise: _minutesToTime(sunrise),
      dhuhr: _minutesToTime(midDay),
      asr: _minutesToTime(asrTime),
      maghrib: _minutesToTime(maghribTime),
      isha: _minutesToTime(ishaTime),
      date: date,
    );
  }

  /// تحويل التاريخ إلى تاريخ جولياني
  static double _dateToJulianDate(DateTime date) {
    final year = date.year;
    final month = date.month;
    final day = date.day;

    double y = year.toDouble();
    double m = month.toDouble();

    if (m <= 2) {
      y -= 1;
      m += 12;
    }

    final a = (y / 100).floor();
    final b = 2 - a + (a / 4).floor();

    return (365.25 * (y + 4716)).floor() +
        (30.6001 * (m + 1)).floor() +
        day +
        b -
        1524.5;
  }

  /// حساب إحداثيات الشمس
  static _SolarCoords _solarCoordinates(double julianDate) {
    final d = julianDate - 2451545.0;

    // حساب الميل الشمسي للشمس
    final g = (357.529 + 0.98560028 * d) % 360;
    final q = (280.459 + 0.98564736 * d) % 360;
    final l = (q + 1.915 * sin(g * _deg2Rad) + 0.020 * sin(2 * g * _deg2Rad)) % 360;

    final e = 23.439 - 0.00000036 * d;

    final declination = asin(sin(e * _deg2Rad) * sin(l * _deg2Rad)) * _rad2Deg;

    return _SolarCoords(
      declination: declination,
      julianDay: julianDate,
    );
  }

  /// حساب معادلة الوقت
  static double _equationOfTime(double julianDay) {
    final d = julianDay - 2451545.0;

    final g = (357.529 + 0.98560028 * d) % 360;
    final q = (280.459 + 0.98564736 * d) % 360;
    final l = (q + 1.915 * sin(g * _deg2Rad) + 0.020 * sin(2 * g * _deg2Rad)) % 360;

    final e = 23.439 - 0.00000036 * d;

    final rightAscension = atan2(
      cos(e * _deg2Rad) * sin(l * _deg2Rad),
      cos(l * _deg2Rad),
    );

    final eqt = q / 15 - rightAscension / _deg2Rad / 15;
    return eqt;
  }

  /// حساب منتصف النهار (الظهيرة الشمسية)
  static double _computeMidDay(double equationOfTime, double longitude) {
    final transit = 12.0 - equationOfTime - (longitude / 15.0);
    return transit;
  }

  /// حساب وقت العصر
  static double _computeAsr(int factor, double declination, double midDay) {
    final angle = atan(1.0 / (factor + tan((23.44).abs() * _deg2Rad)));
    final asr = midDay + 0.5 * _arcCos(
      -tan(declination * _deg2Rad) * tan(angle) / _rad2Deg,
    );
    return asr;
  }

  /// حساب وقت الشروق
  static double _computeSunriseTime(
    double angle,
    double declination,
    double midDay,
    double latitude,
  ) {
    final cosHA = (-sin(angle * _deg2Rad) -
        sin(declination * _deg2Rad) * sin(latitude * _deg2Rad)) /
        (cos(declination * _deg2Rad) * cos(latitude * _deg2Rad));

    final ha = acos(cosHA) * _rad2Deg;
    return midDay - ha / 15.0;
  }

  /// حساب وقت الغروب
  static double _computeSunsetTime(
    double angle,
    double declination,
    double midDay,
    double latitude,
  ) {
    final cosHA = (-sin(angle * _deg2Rad) -
        sin(declination * _deg2Rad) * sin(latitude * _deg2Rad)) /
        (cos(declination * _deg2Rad) * cos(latitude * _deg2Rad));

    final ha = acos(cosHA) * _rad2Deg;
    return midDay + ha / 15.0;
  }

  /// حساب وقت الفجر
  static double _computeFajrTime(
    double angle,
    double declination,
    double midDay,
    double latitude,
  ) {
    final cosHA = (-sin(angle * _deg2Rad) -
        sin(declination * _deg2Rad) * sin(latitude * _deg2Rad)) /
        (cos(declination * _deg2Rad) * cos(latitude * _deg2Rad));

    final ha = acos(cosHA) * _rad2Deg;
    return midDay - ha / 15.0;
  }

  /// حساب وقت المغرب
  static double _computeMaghribTime(
    double angle,
    double declination,
    double midDay,
    double latitude,
  ) {
    final cosHA = (-sin(angle * _deg2Rad) -
        sin(declination * _deg2Rad) * sin(latitude * _deg2Rad)) /
        (cos(declination * _deg2Rad) * cos(latitude * _deg2Rad));

    final ha = acos(cosHA) * _rad2Deg;
    return midDay + ha / 15.0;
  }

  /// حساب وقت العشاء
  static double _computeIshaTime(
    double angle,
    double declination,
    double midDay,
    double latitude,
  ) {
    final cosHA = (-sin(angle * _deg2Rad) -
        sin(declination * _deg2Rad) * sin(latitude * _deg2Rad)) /
        (cos(declination * _deg2Rad) * cos(latitude * _deg2Rad));

    final ha = acos(cosHA) * _rad2Deg;
    return midDay + ha / 15.0;
  }

  /// حساب قوس الظلال (Arc Cosine)
  static double _arcCos(double value) {
    return acos(value.clamp(-1.0, 1.0)) * _rad2Deg;
  }

  /// تحويل من دقائق إلى DateTime
  static DateTime _minutesToTime(double minutes) {
    final hours = minutes.floor();
    final mins = ((minutes - hours) * 60).round();
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day, hours, mins);
  }
}

/// نموذج إحداثيات الشمس
class _SolarCoords {
  final double declination;
  final double julianDay;

  _SolarCoords({required this.declination, required this.julianDay});
}

/// نموذج مواقيت الصلاة
class PrayerTimes {
  final DateTime fajr;
  final DateTime sunrise;
  final DateTime dhuhr;
  final DateTime asr;
  final DateTime maghrib;
  final DateTime isha;
  final DateTime date;

  PrayerTimes({
    required this.fajr,
    required this.sunrise,
    required this.dhuhr,
    required this.asr,
    required this.maghrib,
    required this.isha,
    required this.date,
  });

  /// الحصول على الصلاة القادمة
  Prayer get nextPrayer {
    final now = DateTime.now();
    final prayers = [
      Prayer(name: 'الفجر', time: fajr),
      Prayer(name: 'الشروق', time: sunrise),
      Prayer(name: 'الظهر', time: dhuhr),
      Prayer(name: 'العصر', time: asr),
      Prayer(name: 'المغرب', time: maghrib),
      Prayer(name: 'العشاء', time: isha),
    ];

    for (final prayer in prayers) {
      if (prayer.time.isAfter(now)) {
        return prayer;
      }
    }

    // إذا مرت جميع الصلوات اليوم، نعرض الفجر القادم
    return Prayer(name: 'الفجر', time: fajr.add(const Duration(days: 1)));
  }

  /// حساب المدة المتبقية للصلاة القادمة
  Duration get timeToNextPrayer {
    final now = DateTime.now();
    final next = nextPrayer.time;
    return next.difference(now);
  }
}

/// نموذج الصلاة
class Prayer {
  final String name;
  final DateTime time;

  Prayer({required this.name, required this.time});
}

/// طرق الحساب المعتمدة عالمياً
enum CalculationMethod {
  /// رابطة العالم الإسلامي (الاتجاه العام)
  muslimWorldLeague(fajrAngle: 18.0, ishaAngle: 17.0, maghribAngle: 0.833, angle: 0.833),

  /// الجمعية الإسلامية لأمريكا الشمالية
  islamicSocietyOfNorthAmerica(fajrAngle: 15.0, ishaAngle: 15.0, maghribAngle: 0.833, angle: 0.833),

  /// القاهرة (الأزهر)
  egypt(fajrAngle: 19.5, ishaAngle: 17.5, maghribAngle: 0.833, angle: 0.833),

  /// مكة المكرمة
  makkah(fajrAngle: 18.5, ishaAngle: 0.933, maghribAngle: 0.833, angle: 0.833),

  /// كراتشي
  karachi(fajrAngle: 18.0, ishaAngle: 18.0, maghribAngle: 0.833, angle: 0.833),

  /// طهران
  tehran(fajrAngle: 17.7, ishaAngle: 14.0, maghribAngle: 4.5, angle: 4.5);

  final double fajrAngle;
  final double ishaAngle;
  final double maghribAngle;
  final double angle;

  const CalculationMethod({
    required this.fajrAngle,
    required this.ishaAngle,
    required this.maghribAngle,
    required this.angle,
  });
}

/// مذاهب حساب العصر
enum AsrJuristic {
  /// الشافعي والمالكي والحنفي (ظل المثل)
  shafii,

  /// الحنبلي (ظل المثلين)
  hanbali,
}
