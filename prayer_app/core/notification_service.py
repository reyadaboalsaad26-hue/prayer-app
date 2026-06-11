"""
خدمة الإشعارات والتنبيهات
Notification Service - Handles desktop notifications and sound alerts
"""

import os
import json
import threading
import time
from datetime import datetime, timedelta
from typing import Callable, Optional

try:
    from plyer import notification
    HAS_PLYER = True
except ImportError:
    HAS_PLYER = False


class NotificationService:
    """
    خدمة الإشعارات
    تدعم الإشعارات المكتبية والتنبيهات الصوتية
    """

    def __init__(self):
        self._is_running = False
        self._thread: Optional[threading.Thread] = None
        self._callback: Optional[Callable] = None
        self._interval = 30  # فحص كل 30 ثانية
        self._last_notified: dict[str, datetime] = {}

    def send_notification(self, title: str, message: str, timeout: int = 10):
        """إرسال إشعار مكتبي"""
        if HAS_PLYER:
            try:
                notification.notify(
                    title=title,
                    message=message,
                    timeout=timeout,
                )
            except Exception:
                pass

    def send_prayer_notification(self, prayer_name: str):
        """إرسال إشعار صلاة"""
        messages = {
            "الفجر": "حان وقت صلاة الفجر\nأقيموا الصلاة",
            "الظهر": "حان وقت صلاة الظهر\nأقيموا الصلاة",
            "العصر": "حان وقت صلاة العصر\nأقيموا الصلاة",
            "المغرب": "حان وقت صلاة المغرب\nأقيموا الصلاة",
            "العشاء": "حان وقت صلاة العشاء\nأقيموا الصلاة",
            "الشروق": "الشمس طالعة - حان وقت صلاة الشروق",
        }
        msg = messages.get(prayer_name, f"حان وقت صلاة {prayer_name}")
        self.send_notification(f"🕌 وقت الصلاة - {prayer_name}", msg, timeout=30)

    def send_task_reminder(self, task_title: str, prayer_name: str):
        """إرسال تذكير بمهمة"""
        self.send_notification(
            "📋 تذكير",
            f"تذكير بعد صلاة {prayer_name}: {task_title}",
            timeout=15,
        )

    def send_silent_mode_notification(self, activating: bool):
        """إرسال إشعار تغيير الوضع الصامت"""
        if activating:
            self.send_notification("🔇 الوضع الصامت", "تم تفعيل وضع عدم الإزعاج تلقائياً")
        else:
            self.send_notification("🔊 الوضع العادي", "تم إلغاء وضع عدم الإزعاج")

    def start_monitoring(self, prayer_checker: Callable):
        """بدء مراقبة مواقيت الصلاة في الخلفية"""
        if self._is_running:
            return

        self._is_running = True
        self._callback = prayer_checker
        self._thread = threading.Thread(target=self._monitor_loop, daemon=True)
        self._thread.start()

    def _monitor_loop(self):
        """حلقة المراقبة"""
        while self._is_running:
            try:
                if self._callback:
                    self._callback()
            except Exception:
                pass
            time.sleep(self._interval)

    def stop_monitoring(self):
        """إيقاف المراقبة"""
        self._is_running = False
        self._thread = None

    def should_notify(self, prayer_name: str) -> bool:
        """التحقق مما إذا كان ينبغي إرسال إشعار لهذه الصلاة"""
        now = datetime.now()
        last = self._last_notified.get(prayer_name)

        # عدم تكرار الإشعار لنفس الصلاة خلال ساعة
        if last and (now - last).total_seconds() < 3600:
            return False

        self._last_notified[prayer_name] = now
        return True
