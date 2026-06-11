"""
نظام حساب مواقيت الصلاة بدقة فلكية
 Prayer Times Calculation Engine
 Calculates accurate astronomical prayer times based on GPS coordinates
"""

import math
from datetime import datetime, timedelta
from dataclasses import dataclass
from enum import Enum
from typing import Optional


class CalculationMethod(Enum):
    """طرق الحساب المعتمدة عالمياً"""
    MUSLIM_WORLD_LEAGUE = {"fajr": 18.0, "isha": 17.0, "maghrib": 0.833}
    ISLAMIC_SOCIETY_NA = {"fajr": 15.0, "isha": 15.0, "maghrib": 0.833}
    EGYPT = {"fajr": 19.5, "isha": 17.5, "maghrib": 0.833}
    MAKKAH = {"fajr": 18.5, "isha": 0.933, "maghrib": 0.833}
    KARACHI = {"fajr": 18.0, "isha": 18.0, "maghrib": 0.833}
    TEHRAN = {"fajr": 17.7, "isha": 14.0, "maghrib": 4.5}


class AsrJuristic(Enum):
    """مذهب حساب العصر"""
    SHAFII = 1    # ظل المثل
    HANBALI = 2   # ظل المثلين


@dataclass
class PrayerTimes:
    """نموذج مواقيت الصلاة"""
    fajr: datetime
    sunrise: datetime
    dhuhr: datetime
    asr: datetime
    maghrib: datetime
    isha: datetime
    date: datetime

    def get_next_prayer(self) -> tuple[str, datetime]:
        """الحصول على الصلاة القادمة"""
        now = datetime.now()
        prayers = [
            ("الفجر", self.fajr),
            ("الشروق", self.sunrise),
            ("الظهر", self.dhuhr),
            ("العصر", self.asr),
            ("المغرب", self.maghrib),
            ("العشاء", self.isha),
        ]
        for name, time in prayers:
            prayer_dt = now.replace(hour=time.hour, minute=time.minute, second=0)
            if prayer_dt > now:
                return name, prayer_dt

        # جميع الصلوات مررت اليوم - الفجر القادم
        tomorrow = now + timedelta(days=1)
        fajr_tomorrow = tomorrow.replace(
            hour=self.fajr.hour, minute=self.fajr.minute, second=0
        )
        return "الفجر", fajr_tomorrow

    def get_time_to_next(self) -> timedelta:
        """المدة المتبقية للصلاة القادمة"""
        _, next_time = self.get_next_prayer()
        delta = next_time - datetime.now()
        return delta if delta.total_seconds() > 0 else timedelta(0)


class PrayerCalculator:
    """
    محرك حساب مواقيت الصلاة
    يستخدم الخوارزمية الفلكية المعتمدة لحساب أوقات الصلاة بدقة
    """

    DEG2RAD = math.pi / 180.0
    RAD2DEG = 180.0 / math.pi

    def __init__(
        self,
        latitude: float,
        longitude: float,
        method: CalculationMethod = CalculationMethod.MAKKAH,
        asr_juristic: AsrJuristic = AsrJuristic.SHAFII,
        timezone_offset: int = 3,
    ):
        self.latitude = latitude
        self.longitude = longitude
        self.method = method
        self.asr_juristic = asr_juristic
        self.timezone_offset = timezone_offset

    def calculate(self, date: Optional[datetime] = None) -> PrayerTimes:
        """حساب مواقيت الصلاة لتاريخ محدد"""
        if date is None:
            date = datetime.now()

        julian_date = self._to_julian_date(date)
        solar = self._solar_position(julian_date)
        equation_of_time = self._equation_of_time(julian_date)
        midday = self._compute_midday(equation_of_time)

        declination = solar["declination"]

        return PrayerTimes(
            fajr=self._minutes_to_time(
                self._compute_prayer_time(self.method.value["fajr"], declination, midday, "before")
            ),
            sunrise=self._minutes_to_time(
                self._compute_prayer_time(-0.833, declination, midday, "before")
            ),
            dhuhr=self._minutes_to_time(midday + self.timezone_offset),
            asr=self._minutes_to_time(
                self._compute_asr(declination, midday)
            ),
            maghrib=self._minutes_to_time(
                self._compute_prayer_time(self.method.value["maghrib"], declination, midday, "after")
            ),
            isha=self._minutes_to_time(
                self._compute_prayer_time(self.method.value["isha"], declination, midday, "after")
            ),
            date=date,
        )

    def _to_julian_date(self, date: datetime) -> float:
        """تحويل التاريخ الميلادي إلى تاريخ جولياني"""
        y, m, d = date.year, date.month, date.day
        if m <= 2:
            y -= 1
            m += 12
        a = y // 100
        b = 2 - a + a // 4
        return int(365.25 * (y + 4716)) + int(30.6001 * (m + 1)) + d + b - 1524.5

    def _solar_position(self, julian_date: float) -> dict:
        """حساب إحداثيات الشمس"""
        d = julian_date - 2451545.0
        g = math.fmod(357.529 + 0.98560028 * d, 360.0)
        q = math.fmod(280.459 + 0.98564736 * d, 360.0)
        l = math.fmod(
            q + 1.915 * math.sin(g * self.DEG2RAD) + 0.020 * math.sin(2 * g * self.DEG2RAD),
            360.0,
        )
        e = 23.439 - 0.00000036 * d
        declination = math.asin(math.sin(e * self.DEG2RAD) * math.sin(l * self.DEG2RAD)) * self.RAD2DEG
        return {"declination": declination, "longitude": l, "ecliptic": e}

    def _equation_of_time(self, julian_date: float) -> float:
        """حساب معادلة الوقت بالدقائق"""
        d = julian_date - 2451545.0
        g = math.fmod(357.529 + 0.98560028 * d, 360.0)
        q = math.fmod(280.459 + 0.98564736 * d, 360.0)
        l = math.fmod(
            q + 1.915 * math.sin(g * self.DEG2RAD) + 0.020 * math.sin(2 * g * self.DEG2RAD),
            360.0,
        )
        e = 23.439 - 0.00000036 * d
        ra = math.atan2(
            math.cos(e * self.DEG2RAD) * math.sin(l * self.DEG2RAD),
            math.cos(l * self.DEG2RAD),
        )
        eqt = q / 15.0 - ra / self.DEG2RAD / 15.0
        return eqt

    def _compute_midday(self, equation_of_time: float) -> float:
        """حساب منتصف النهار (الظهيرة الشمسية)"""
        return 12.0 - equation_of_time - (self.longitude / 15.0)

    def _compute_asr(self, declination: float, midday: float) -> float:
        """حساب وقت العصر"""
        factor = self.asr_juristic.value
        angle = math.atan(1.0 / (factor + abs(math.tan((23.44) * self.DEG2RAD))))
        cos_ha = (
            -math.tan(declination * self.DEG2RAD) * math.tan(angle)
        ) / 1.0
        cos_ha = max(-1.0, min(1.0, cos_ha))
        ha = math.acos(cos_ha) * self.RAD2DEG
        return midday + 0.5 * (ha / 15.0) * 2

    def _compute_prayer_time(
        self, angle: float, declination: float, midday: float, position: str
    ) -> float:
        """حساب وقت صلاة بناءً على الزاوية"""
        cos_ha = (
            -math.sin(angle * self.DEG2RAD)
            - math.sin(declination * self.DEG2RAD) * math.sin(self.latitude * self.DEG2RAD)
        ) / (
            math.cos(declination * self.DEG2RAD) * math.cos(self.latitude * self.DEG2RAD)
        )
        cos_ha = max(-1.0, min(1.0, cos_ha))
        ha = math.acos(cos_ha) * self.RAD2DEG

        if position == "before":
            return midday - ha / 15.0
        else:
            return midday + ha / 15.0

    def _minutes_to_time(self, minutes: float) -> datetime:
        """تحويل من دقائق إلى datetime"""
        minutes = minutes % (24 * 60)
        h = int(minutes // 60)
        m = int(minutes % 60)
        now = datetime.now()
        return now.replace(hour=min(h, 23), minute=min(m, 59), second=0, microsecond=0)
