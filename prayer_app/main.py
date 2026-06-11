"""
نقطة دخول التطبيق الرئيسي
Prayer App - Main Entry Point
"""

import sys
import os

# إضافة مسار المشروع
sys.path.insert(0, os.path.dirname(os.path.dirname(__file__)))

from ui.main_window import run_app


if __name__ == "__main__":
    run_app()
