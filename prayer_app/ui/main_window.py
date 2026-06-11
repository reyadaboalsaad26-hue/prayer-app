"""
النافذة الرئيسية للتطبيق
Main Application Window - Modern UI with CustomTkinter
"""

import customtkinter as ctk
from tkinter import messagebox
from datetime import datetime, timedelta
import threading
import time

import sys
import os
sys.path.insert(0, os.path.dirname(os.path.dirname(__file__)))

from core.prayer_calculator import PrayerCalculator, CalculationMethod, AsrJuristic
from core.location_service import LocationService, Location
from core.task_service import TaskService
from core.notification_service import NotificationService


# إعداد المظهر العام
ctk.set_appearance_mode("dark")
ctk.set_default_color_theme("blue")

# الألوان
COLORS = {
    "bg_dark": "#0F0F1A",
    "bg_card": "#1A1A2E",
    "bg_card_hover": "#25253E",
    "primary": "#6C63FF",
    "primary_light": "#8B83FF",
    "accent": "#FF6B6B",
    "text": "#FFFFFF",
    "text_dim": "#9999AA",
    "success": "#4CAF50",
    "warning": "#FFC107",
}


class PrayerApp(ctk.CTk):
    """التطبيق الرئيسي لمواقيت الصلاة"""

    def __init__(self):
        super().__init__()

        # إعداد النافذة
        self.title("🕌 مواقيت الصلاة والإنتاجية")
        self.geometry("500x900")
        self.minsize(450, 700)
        self.configure(fg_color=COLORS["bg_dark"])

        # الخدمات
        self.location_service = LocationService()
        self.task_service = TaskService()
        self.notification_service = NotificationService()

        # الحالة
        self.prayer_times = None
        self.current_tab = "home"

        # بناء الواجهة
        self._build_ui()

        # تحميل البيانات الأولية
        self._load_prayer_times()

        # بدء العداد التنازلي
        self._start_countdown()

        # بدء مراقبة الإشعارات في الخلفية
        self._start_background_monitoring()

    def _build_ui(self):
        """بناء واجهة المستخدم"""
        # الحاوية الرئيسية
        self.main_container = ctk.CTkFrame(self, fg_color="transparent")
        self.main_container.pack(fill="both", expand=True, padx=15, pady=15)

        # شريط العنوان
        self._build_header()

        # محتوى الصفحة
        self.content_frame = ctk.CTkFrame(self.main_container, fg_color="transparent")
        self.content_frame.pack(fill="both", expand=True, pady=(15, 0))

        # شريط التنقل السفلي
        self._build_bottom_nav()

        # عرض الصفحة الرئيسية
        self._show_home()

    def _build_header(self):
        """بناء شريط العنوان العلوي"""
        header = ctk.CTkFrame(self.main_container, fg_color="transparent", height=50)
        header.pack(fill="x")

        # العنوان
        title = ctk.CTkLabel(
            header,
            text="مواقيت الصلاة",
            font=ctk.CTkFont(size=22, weight="bold"),
            text_color=COLORS["text"],
        )
        title.pack(side="left", pady=10)

        # اسم المدينة
        self.city_label = ctk.CTkLabel(
            header,
            text="",
            font=ctk.CTkFont(size=13),
            text_color=COLORS["text_dim"],
        )
        self.city_label.pack(side="left", padx=10, pady=10)

        # زر الإعدادات
        settings_btn = ctk.CTkButton(
            header,
            text="⚙️",
            width=40,
            height=40,
            corner_radius=10,
            fg_color=COLORS["bg_card"],
            hover_color=COLORS["bg_card_hover"],
            font=ctk.CTkFont(size=18),
            command=self._show_settings,
        )
        settings_btn.pack(side="right", pady=10)

    def _build_bottom_nav(self):
        """بناء شريط التنقل السفلي"""
        nav = ctk.CTkFrame(self.main_container, fg_color=COLORS["bg_card"], corner_radius=15, height=60)
        nav.pack(fill="x", side="bottom")

        buttons = [
            ("🏠", "الرئيسية", self._show_home),
            ("📋", "مهامي", self._show_tasks),
            ("📊", "إحصائيات", self._show_stats),
        ]

        for icon, text, command in buttons:
            btn = ctk.CTkButton(
                nav,
                text=f"{icon}\n{text}",
                width=100,
                height=50,
                corner_radius=10,
                fg_color="transparent",
                hover_color=COLORS["bg_card_hover"],
                font=ctk.CTkFont(size=11),
                command=command,
            )
            btn.pack(side="left", expand=True, padx=5, pady=5)

    def _clear_content(self):
        """مسح محتوى الصفحة الحالية"""
        for widget in self.content_frame.winfo_children():
            widget.destroy()

    def _show_home(self):
        """عرض الصفحة الرئيسية"""
        self._clear_content()
        self.current_tab = "home"

        # بطاقة الصلاة القادمة
        self._build_next_prayer_card()

        # قائمة مواقيت الصلاة
        self._build_prayer_list()

        # زر تحديث الموقع
        self._build_location_section()

    def _build_next_prayer_card(self):
        """بناء بطاقة الصلاة القادمة مع العداد التنازلي"""
        card = ctk.CTkFrame(
            self.content_frame,
            fg_color=COLORS["primary"],
            corner_radius=20,
            height=200,
        )
        card.pack(fill="x", pady=(0, 15))
        card.pack_propagate(False)

        # عنوان "الصلاة القادمة"
        ctk.CTkLabel(
            card,
            text="الصلاة القادمة",
            font=ctk.CTkFont(size=14),
            text_color="#BBBBCC",
        ).pack(pady=(20, 5))

        # اسم الصلاة
        self.next_prayer_name = ctk.CTkLabel(
            card,
            text="--",
            font=ctk.CTkFont(size=32, weight="bold"),
            text_color="#FFFFFF",
        )
        self.next_prayer_name.pack(pady=5)

        # العداد التنازلي
        self.countdown_label = ctk.CTkLabel(
            card,
            text="00:00:00",
            font=ctk.CTkFont(size=42, weight="bold"),
            text_color="#FFFFFF",
        )
        self.countdown_label.pack(pady=5)

        # وقت الصلاة
        self.next_prayer_time = ctk.CTkLabel(
            card,
            text="--:--",
            font=ctk.CTkFont(size=16),
            text_color="#AABBCC",
        )
        self.next_prayer_time.pack(pady=(0, 15))

    def _build_prayer_list(self):
        """بناء قائمة مواقيت الصلاة"""
        container = ctk.CTkFrame(self.content_frame, fg_color="transparent")
        container.pack(fill="x")

        prayers_data = [
            ("🌙", "الفجر"),
            ("🌅", "الشروق"),
            ("☀️", "الظهر"),
            ("🌤️", "العصر"),
            ("🌇", "المغرب"),
            ("🌌", "العشاء"),
        ]

        self.prayer_labels = {}

        for icon, name in prayers_data:
            row = ctk.CTkFrame(container, fg_color=COLORS["bg_card"], corner_radius=12, height=50)
            row.pack(fill="x", pady=3)
            row.pack_propagate(False)

            ctk.CTkLabel(row, text=icon, font=ctk.CTkFont(size=20)).pack(side="left", padx=15)
            ctk.CTkLabel(
                row,
                text=name,
                font=ctk.CTkFont(size=15),
                text_color=COLORS["text"],
            ).pack(side="left", padx=5)

            time_label = ctk.CTkLabel(
                row,
                text="--:--",
                font=ctk.CTkFont(size=15, weight="bold"),
                text_color=COLORS["primary_light"],
            )
            time_label.pack(side="right", padx=15)
            self.prayer_labels[name] = time_label

    def _build_location_section(self):
        """بناء قسم الموقع"""
        section = ctk.CTkFrame(self.content_frame, fg_color="transparent")
        section.pack(fill="x", pady=15)

        ctk.CTkButton(
            section,
            text="📍 تحديث الموقع",
            height=40,
            corner_radius=10,
            fg_color=COLORS["bg_card"],
            hover_color=COLORS["bg_card_hover"],
            font=ctk.CTkFont(size=13),
            command=self._update_location,
        ).pack(fill="x")

    def _show_tasks(self):
        """عرض شاشة المهام"""
        self._clear_content()
        self.current_tab = "tasks"

        # العنوان
        header_frame = ctk.CTkFrame(self.content_frame, fg_color="transparent")
        header_frame.pack(fill="x", pady=(0, 15))

        ctk.CTkLabel(
            header_frame,
            text="📋 مهامي المرتبطة بالصلاة",
            font=ctk.CTkFont(size=18, weight="bold"),
            text_color=COLORS["text"],
        ).pack(side="left")

        # زر إضافة مهمة
        ctk.CTkButton(
            header_frame,
            text="+ إضافة",
            width=80,
            height=35,
            corner_radius=10,
            fg_color=COLORS["primary"],
            hover_color=COLORS["primary_light"],
            font=ctk.CTkFont(size=12),
            command=self._show_add_task_dialog,
        ).pack(side="right")

        # قائمة المهام
        tasks = self.task_service.get_pending_tasks()
        if not tasks:
            empty_frame = ctk.CTkFrame(self.content_frame, fg_color=COLORS["bg_card"], corner_radius=15)
            empty_frame.pack(fill="x", pady=20)

            ctk.CTkLabel(
                empty_frame,
                text="📭",
                font=ctk.CTkFont(size=50),
            ).pack(pady=(30, 10))

            ctk.CTkLabel(
                empty_frame,
                text="لا توجد مهام بعد",
                font=ctk.CTkFont(size=16),
                text_color=COLORS["text_dim"],
            ).pack(pady=(0, 10))

            ctk.CTkLabel(
                empty_frame,
                text="اضغط '+' لإضافة مهمة جديدة",
                font=ctk.CTkFont(size=12),
                text_color=COLORS["text_dim"],
            ).pack(pady=(0, 30))
        else:
            for task in tasks:
                self._build_task_item(task)

    def _build_task_item(self, task):
        """بناء عنصر مهمة"""
        frame = ctk.CTkFrame(
            self.content_frame,
            fg_color=COLORS["bg_card"],
            corner_radius=12,
            height=70,
        )
        frame.pack(fill="x", pady=3)
        frame.pack_propagate(False)

        # زر الإكمال
        check_btn = ctk.CTkButton(
            frame,
            text="✓",
            width=30,
            height=30,
            corner_radius=15,
            fg_color=COLORS["success"],
            hover_color="#45A049",
            font=ctk.CTkFont(size=14),
            command=lambda t=task: self._complete_task(t.id),
        )
        check_btn.pack(side="left", padx=15)

        # معلومات المهمة
        info_frame = ctk.CTkFrame(frame, fg_color="transparent")
        info_frame.pack(side="left", fill="y", expand=True, pady=10)

        ctk.CTkLabel(
            info_frame,
            text=task.title,
            font=ctk.CTkFont(size=14, weight="bold"),
            text_color=COLORS["text"],
            anchor="w",
        ).pack(anchor="w")

        ctk.CTkLabel(
            info_frame,
            text=f"⏰ بعد صلاة {task.prayer_name} بـ {task.minutes_after_prayer} دقيقة",
            font=ctk.CTkFont(size=11),
            text_color=COLORS["text_dim"],
            anchor="w",
        ).pack(anchor="w")

        # زر الحذف
        ctk.CTkButton(
            frame,
            text="🗑️",
            width=30,
            height=30,
            corner_radius=15,
            fg_color=COLORS["accent"],
            hover_color="#FF4444",
            font=ctk.CTkFont(size=14),
            command=lambda t=task: self._delete_task(t.id),
        ).pack(side="right", padx=15)

    def _show_stats(self):
        """عرض شاشة الإحصائيات"""
        self._clear_content()
        self.current_tab = "stats"

        ctk.CTkLabel(
            self.content_frame,
            text="📊 إحصائياتي",
            font=ctk.CTkFont(size=18, weight="bold"),
            text_color=COLORS["text"],
        ).pack(pady=(0, 20))

        stats = self.task_service.get_stats()

        # بطاقة إحصائية
        stats_cards = [
            ("📋", "إجمالي المهام", str(stats["total"]), COLORS["primary"]),
            ("✅", "المهام المكتملة", str(stats["completed"]), COLORS["success"]),
            ("⏳", "قيد الانتظار", str(stats["pending"]), COLORS["warning"]),
        ]

        for icon, label, value, color in stats_cards:
            card = ctk.CTkFrame(
                self.content_frame,
                fg_color=COLORS["bg_card"],
                corner_radius=15,
                height=80,
            )
            card.pack(fill="x", pady=5)
            card.pack_propagate(False)

            ctk.CTkLabel(card, text=icon, font=ctk.CTkFont(size=30)).pack(side="left", padx=20)
            ctk.CTkLabel(
                card,
                text=label,
                font=ctk.CTkFont(size=13),
                text_color=COLORS["text_dim"],
            ).pack(side="left")
            ctk.CTkLabel(
                card,
                text=value,
                font=ctk.CTkFont(size=28, weight="bold"),
                text_color=color,
            ).pack(side="right", padx=20)

        # معلومات الموقع
        loc = self.location_service.get_location()
        loc_card = ctk.CTkFrame(
            self.content_frame,
            fg_color=COLORS["bg_card"],
            corner_radius=15,
        )
        loc_card.pack(fill="x", pady=15)

        ctk.CTkLabel(
            loc_card,
            text="📍 الموقع الحالي",
            font=ctk.CTkFont(size=14, weight="bold"),
            text_color=COLORS["text"],
        ).pack(pady=(15, 5))

        ctk.CTkLabel(
            loc_card,
            text=f"{loc.city or 'موقع مخصص'} - {loc.latitude:.4f}, {loc.longitude:.4f}",
            font=ctk.CTkFont(size=12),
            text_color=COLORS["text_dim"],
        ).pack(pady=(0, 15))

    def _show_settings(self):
        """عرض شاشة الإعدادات"""
        dialog = ctk.CTkToplevel(self)
        dialog.title("الإعدادات")
        dialog.geometry("350x450")
        dialog.configure(fg_color=COLORS["bg_dark"])
        dialog.transient(self)
        dialog.grab_set()

        ctk.CTkLabel(
            dialog,
            text="⚙️ الإعدادات",
            font=ctk.CTkFont(size=18, weight="bold"),
            text_color=COLORS["text"],
        ).pack(pady=20)

        # اختيار المدينة
        ctk.CTkLabel(
            dialog,
            text="المدينة:",
            font=ctk.CTkFont(size=13),
            text_color=COLORS["text_dim"],
        ).pack(pady=(10, 5))

        city_var = ctk.StringVar(value=self.location_service.get_location().city or "مكة المكرمة")
        cities = self.location_service.get_cities_list()

        city_menu = ctk.CTkOptionMenu(
            dialog,
            variable=city_var,
            values=cities,
            width=280,
            fg_color=COLORS["bg_card"],
            button_color=COLORS["primary"],
        )
        city_menu.pack(pady=5)

        # طريقة الحساب
        ctk.CTkLabel(
            dialog,
            text="طريقة الحساب:",
            font=ctk.CTkFont(size=13),
            text_color=COLORS["text_dim"],
        ).pack(pady=(15, 5))

        method_var = ctk.StringVar(value="مكة المكرمة")
        methods = ["مكة المكرمة", "رابطة العالم الإسلامي", "القاهرة", "كراتشي", "طهران"]

        method_menu = ctk.CTkOptionMenu(
            dialog,
            variable=method_var,
            values=methods,
            width=280,
            fg_color=COLORS["bg_card"],
            button_color=COLORS["primary"],
        )
        method_menu.pack(pady=5)

        # حفظ
        def save_settings():
            city_name = city_var.get()
            self.location_service.set_city(city_name)
            self._load_prayer_times()
            dialog.destroy()
            messagebox.showinfo("تم", "تم حفظ الإعدادات بنجاح")

        ctk.CTkButton(
            dialog,
            text="💾 حفظ",
            width=280,
            height=40,
            corner_radius=10,
            fg_color=COLORS["primary"],
            hover_color=COLORS["primary_light"],
            font=ctk.CTkFont(size=14),
            command=save_settings,
        ).pack(pady=25)

    def _show_add_taskDialog(self):
        """عرض نافذة إضافة مهمة"""
        self._show_add_task_dialog()

    def _show_add_task_dialog(self):
        """عرض نافذة إضافة مهمة"""
        dialog = ctk.CTkToplevel(self)
        dialog.title("إضافة مهمة")
        dialog.geometry("350x400")
        dialog.configure(fg_color=COLORS["bg_dark"])
        dialog.transient(self)
        dialog.grab_set()

        ctk.CTkLabel(
            dialog,
            text="➕ مهمة جديدة",
            font=ctk.CTkFont(size=18, weight="bold"),
            text_color=COLORS["text"],
        ).pack(pady=20)

        # عنوان المهمة
        ctk.CTkLabel(
            dialog,
            text="عنوان المهمة:",
            font=ctk.CTkFont(size=13),
            text_color=COLORS["text_dim"],
        ).pack(pady=(10, 5))

        title_entry = ctk.CTkEntry(
            dialog,
            width=280,
            placeholder_text="مثال: قراءة القرآن",
            fg_color=COLORS["bg_card"],
            border_color=COLORS["primary"],
        )
        title_entry.pack(pady=5)

        # اختيار الصلاة
        ctk.CTkLabel(
            dialog,
            text="مرتبطة بصلاة:",
            font=ctk.CTkFont(size=13),
            text_color=COLORS["text_dim"],
        ).pack(pady=(15, 5))

        prayer_var = ctk.StringVar(value="الفجر")
        prayer_menu = ctk.CTkOptionMenu(
            dialog,
            variable=prayer_var,
            values=TaskService.PRAYER_NAMES,
            width=280,
            fg_color=COLORS["bg_card"],
            button_color=COLORS["primary"],
        )
        prayer_menu.pack(pady=5)

        # الدقائق بعد الصلاة
        ctk.CTkLabel(
            dialog,
            text="بعد الصلاة بـ:",
            font=ctk.CTkFont(size=13),
            text_color=COLORS["text_dim"],
        ).pack(pady=(15, 5))

        minutes_slider = ctk.CTkSlider(
            dialog,
            from_=5,
            to=60,
            number_of_steps=11,
            width=280,
            button_color=COLORS["primary"],
        )
        minutes_slider.set(15)
        minutes_slider.pack(pady=5)

        minutes_label = ctk.CTkLabel(
            dialog,
            text="15 دقيقة",
            font=ctk.CTkFont(size=12),
            text_color=COLORS["text_dim"],
        )
        minutes_label.pack()

        def update_minutes(value):
            minutes_label.configure(text=f"{int(value)} دقيقة")

        minutes_slider.configure(command=update_minutes)

        # حفظ
        def save_task():
            title = title_entry.get().strip()
            if not title:
                messagebox.showwarning("تنبيه", "أدخل عنوان المهمة")
                return

            self.task_service.add_task(
                title=title,
                prayer_name=prayer_var.get(),
                minutes_after_prayer=int(minutes_slider.get()),
            )
            dialog.destroy()
            if self.current_tab == "tasks":
                self._show_tasks()

        ctk.CTkButton(
            dialog,
            text="💾 حفظ المهمة",
            width=280,
            height=40,
            corner_radius=10,
            fg_color=COLORS["primary"],
            hover_color=COLORS["primary_light"],
            font=ctk.CTkFont(size=14),
            command=save_task,
        ).pack(pady=20)

    def _load_prayer_times(self):
        """تحميل وعرض مواقيت الصلاة"""
        loc = self.location_service.get_location()
        self.city_label.configure(text=str(loc))

        calc = PrayerCalculator(
            latitude=loc.latitude,
            longitude=loc.longitude,
            timezone_offset=self.location_service.get_timezone_offset(),
        )
        self.prayer_times = calc.calculate()

        # تحديث الواجهة
        self._update_prayer_display()

    def _update_prayer_display(self):
        """تحديث عرض مواقيت الصلاة"""
        if not self.prayer_times:
            return

        prayer_map = {
            "الفجر": self.prayer_times.fajr,
            "الشروق": self.prayer_times.sunrise,
            "الظهر": self.prayer_times.dhuhr,
            "العصر": self.prayer_times.asr,
            "المغرب": self.prayer_times.maghrib,
            "العشاء": self.prayer_times.isha,
        }

        for name, time_val in prayer_map.items():
            if name in self.prayer_labels:
                time_str = f"{time_val.hour:02d}:{time_val.minute:02d}"
                self.prayer_labels[name].configure(text=time_str)

        # الصلاة القادمة
        next_name, next_time = self.prayer_times.get_next_prayer()
        self.next_prayer_name.configure(text=next_name)
        self.next_prayer_time.configure(text=f"{next_time.hour:02d}:{next_time.minute:02d}")

    def _update_countdown_display(self):
        """تحديث العداد التنازلي"""
        if not self.prayer_times:
            return

        delta = self.prayer_times.get_time_to_next()
        hours = int(delta.total_seconds() // 3600)
        minutes = int((delta.total_seconds() % 3600) // 60)
        seconds = int(delta.total_seconds() % 60)

        self.countdown_label.configure(
            text=f"{hours:02d}:{minutes:02d}:{seconds:02d}"
        )

    def _start_countdown(self):
        """بدء العداد التنازلي"""
        def update():
            self._update_countdown_display()
            self.after(1000, update)
        self.after(1000, update)

    def _update_location(self):
        """تحديث الموقع"""
        self._load_prayer_times()
        messagebox.showinfo("تم", "تم تحديث مواقيت الصلاة")

    def _complete_task(self, task_id):
        """إكمال مهمة"""
        self.task_service.complete_task(task_id)
        if self.current_tab == "tasks":
            self._show_tasks()

    def _delete_task(self, task_id):
        """حذف مهمة"""
        if messagebox.askyesno("تأكيد", "هل تريد حذف هذه المهمة؟"):
            self.task_service.delete_task(task_id)
            if self.current_tab == "tasks":
                self._show_tasks()

    def _start_background_monitoring(self):
        """بدء مراقبة مواقيت الصلاة في الخلفية"""
        def check_prayers():
            if self.prayer_times:
                delta = self.prayer_times.get_time_to_next()
                # إرسال إشعار عند اقتراب الصلاة (5 دقائق)
                if timedelta(minutes=4) < delta <= timedelta(minutes=5):
                    next_name, _ = self.prayer_times.get_next_prayer()
                    if self.notification_service.should_notify(next_name):
                        self.notification_service.send_prayer_notification(next_name)

        self.notification_service.start_monitoring(check_prayers)


def run_app():
    """تشغيل التطبيق"""
    app = PrayerApp()
    app.mainloop()
