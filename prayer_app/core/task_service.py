"""
خدمة إدارة المهام المرتبطة بالصلاة
Task Service - Manages tasks linked to prayer times
"""

import json
import os
import uuid
from dataclasses import dataclass, field, asdict
from datetime import datetime, timedelta
from typing import Optional


DATA_DIR = os.path.join(os.path.dirname(os.path.dirname(__file__)), "data")
TASKS_FILE = os.path.join(DATA_DIR, "tasks.json")


@dataclass
class PrayerTask:
    """نموذج المهمة المرتبطة بالصلاة"""
    id: str
    title: str
    prayer_name: str
    minutes_after_prayer: int
    description: str = ""
    is_completed: bool = False
    created_at: str = ""
    completed_at: str = ""

    def __post_init__(self):
        if not self.created_at:
            self.created_at = datetime.now().isoformat()

    def to_dict(self) -> dict:
        return asdict(self)

    @classmethod
    def from_dict(cls, data: dict) -> "PrayerTask":
        return cls(**data)

    def get_reminder_time(self, prayer_time: datetime) -> datetime:
        """حساب وقت التذكير بعد الصلاة"""
        return prayer_time + timedelta(minutes=self.minutes_after_prayer)


class TaskService:
    """
    خدمة إدارة المهام
    تدعم الإضافة والتعديل والحذف والحفظ المحلي
    """

    PRAYER_NAMES = ["الفجر", "الظهر", "العصر", "المغرب", "العشاء"]

    def __init__(self):
        self._tasks: list[PrayerTask] = []
        self._load_tasks()

    def _load_tasks(self):
        """تحميل المهام من الملف"""
        if os.path.exists(TASKS_FILE):
            try:
                with open(TASKS_FILE, "r", encoding="utf-8") as f:
                    data = json.load(f)
                    self._tasks = [PrayerTask.from_dict(t) for t in data]
            except (json.JSONDecodeError, KeyError):
                self._tasks = []

    def _save_tasks(self):
        """حفظ المهام في الملف"""
        os.makedirs(DATA_DIR, exist_ok=True)
        with open(TASKS_FILE, "w", encoding="utf-8") as f:
            json.dump(
                [t.to_dict() for t in self._tasks],
                f,
                ensure_ascii=False,
                indent=2,
            )

    def get_all_tasks(self) -> list[PrayerTask]:
        """الحصول على جميع المهام"""
        return self._tasks.copy()

    def get_pending_tasks(self) -> list[PrayerTask]:
        """الحصول على المهام غير المكتملة"""
        return [t for t in self._tasks if not t.is_completed]

    def get_completed_tasks(self) -> list[PrayerTask]:
        """الحصول على المهام المكتملة"""
        return [t for t in self._tasks if t.is_completed]

    def get_tasks_for_prayer(self, prayer_name: str) -> list[PrayerTask]:
        """الحصول على مهام صلاة محددة"""
        return [t for t in self._tasks if t.prayer_name == prayer_name]

    def add_task(
        self,
        title: str,
        prayer_name: str,
        minutes_after_prayer: int = 15,
        description: str = "",
    ) -> PrayerTask:
        """إضافة مهمة جديدة"""
        task = PrayerTask(
            id=str(uuid.uuid4())[:8],
            title=title,
            prayer_name=prayer_name,
            minutes_after_prayer=minutes_after_prayer,
            description=description,
        )
        self._tasks.append(task)
        self._save_tasks()
        return task

    def complete_task(self, task_id: str) -> bool:
        """تحديد مهمة كمكتملة"""
        for task in self._tasks:
            if task.id == task_id:
                task.is_completed = True
                task.completed_at = datetime.now().isoformat()
                self._save_tasks()
                return True
        return False

    def delete_task(self, task_id: str) -> bool:
        """حذف مهمة"""
        for i, task in enumerate(self._tasks):
            if task.id == task_id:
                self._tasks.pop(i)
                self._save_tasks()
                return True
        return False

    def update_task(self, task_id: str, **kwargs) -> bool:
        """تحديث مهمة"""
        for task in self._tasks:
            if task.id == task_id:
                for key, value in kwargs.items():
                    if hasattr(task, key):
                        setattr(task, key, value)
                self._save_tasks()
                return True
        return False

    def get_stats(self) -> dict:
        """إحصائيات المهام"""
        total = len(self._tasks)
        completed = len([t for t in self._tasks if t.is_completed])
        return {
            "total": total,
            "completed": completed,
            "pending": total - completed,
        }
