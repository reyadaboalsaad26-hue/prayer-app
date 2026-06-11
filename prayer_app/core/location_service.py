"""
خدمة تحديد الموقع الجغرافي
Location Service - Handles GPS coordinates and geocoding
"""

import json
import os
from dataclasses import dataclass
from typing import Optional


DATA_DIR = os.path.join(os.path.dirname(os.path.dirname(__file__)), "data")
SETTINGS_FILE = os.path.join(DATA_DIR, "settings.json")


@dataclass
class Location:
    """نموذج الموقع الجغرافي"""
    latitude: float
    longitude: float
    city: str = ""
    country: str = ""

    def __str__(self):
        return f"{self.latitude:.4f}, {self.longitude:.4f}" + (f" ({self.city})" if self.city else "")


class LocationService:
    """
    خدمة إدارة الموقع الجغرافي
    تدعم التخزين المحلي وتحديد الموقع يدوياً
    """

    # مواقع افتراضية للمدن الكبرى العربية
    PRESET_CITIES = {
        "مكة المكرمة": Location(21.4225, 39.8262, "مكة المكرمة", "المملكة العربية السعودية"),
        "المدينة المنورة": Location(24.4672, 39.6112, "المدينة المنورة", "المملكة العربية السعودية"),
        "الرياض": Location(24.7136, 46.6753, "الرياض", "المملكة العربية السعودية"),
        "القاهرة": Location(30.0444, 31.2357, "القاهرة", "مصر"),
        "الدوحة": Location(25.2854, 51.5310, "الدوحة", "قطر"),
        "دبي": Location(25.2048, 55.2708, "دبي", "الإمارات"),
        "عمّان": Location(31.9454, 35.9284, "عمّان", "الأردن"),
        "بيروت": Location(33.8938, 35.5018, "بيروت", "لبنان"),
        "الكويت": Location(29.3759, 47.9774, "الكويت", "الكويت"),
        "المنامة": Location(26.2285, 50.5860, "المنامة", "البحرين"),
        "مسقط": Location(23.5880, 58.3829, "مسقط", "عُمان"),
        "الرباط": Location(34.0209, -6.8416, "الرباط", "المغرب"),
        "تونس": Location(36.8065, 10.1815, "تونس", "تونس"),
        "طرابلس": Location(32.8872, 13.1913, "طرابلس", "ليبيا"),
        "الخرطوم": Location(15.5007, 32.5599, "الخرطوم", "السودان"),
        "بغداد": Location(33.3152, 44.3661, "بغداد", "العراق"),
    }

    def __init__(self):
        self._current_location: Optional[Location] = None
        self._load_settings()

    def _load_settings(self):
        """تحميل الإعدادات المحفوظة"""
        if os.path.exists(SETTINGS_FILE):
            try:
                with open(SETTINGS_FILE, "r", encoding="utf-8") as f:
                    data = json.load(f)
                    loc = data.get("location", {})
                    if loc:
                        self._current_location = Location(
                            latitude=loc["latitude"],
                            longitude=loc["longitude"],
                            city=loc.get("city", ""),
                            country=loc.get("country", ""),
                        )
            except (json.JSONDecodeError, KeyError):
                pass

    def _save_settings(self):
        """حفظ الإعدادات محلياً"""
        os.makedirs(DATA_DIR, exist_ok=True)
        data = {}
        if os.path.exists(SETTINGS_FILE):
            with open(SETTINGS_FILE, "r", encoding="utf-8") as f:
                data = json.load(f)

        if self._current_location:
            data["location"] = {
                "latitude": self._current_location.latitude,
                "longitude": self._current_location.longitude,
                "city": self._current_location.city,
                "country": self._current_location.country,
            }

        with open(SETTINGS_FILE, "w", encoding="utf-8") as f:
            json.dump(data, f, ensure_ascii=False, indent=2)

    def get_location(self) -> Location:
        """الحصول على الموقع الحالي"""
        if self._current_location:
            return self._current_location
        return self.PRESET_CITIES["مكة المكرمة"]

    def set_location(self, location: Location):
        """تعيين موقع جديد"""
        self._current_location = location
        self._save_settings()

    def set_city(self, city_name: str) -> bool:
        """تعيين الموقع بالاسم"""
        if city_name in self.PRESET_CITIES:
            self._current_location = self.PRESET_CITIES[city_name]
            self._save_settings()
            return True
        return False

    def set_coordinates(self, lat: float, lng: float, city: str = "", country: str = ""):
        """تعيين الموقع بالإحداثيات"""
        self._current_location = Location(lat, lng, city, country)
        self._save_settings()

    def get_cities_list(self) -> list[str]:
        """الحصول على قائمة المدن المتاحة"""
        return list(self.PRESET_CITIES.keys())

    def get_timezone_offset(self) -> int:
        """الحصول على فرق التوقيت (تقريبي)"""
        lng = self.get_location().longitude
        return round(lng / 15.0)
