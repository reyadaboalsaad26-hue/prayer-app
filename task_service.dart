import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

/// نموذج المهمة المرتبطة بالصلاة
class PrayerTask {
  final String id;
  final String title;
  final String? description;
  final String prayerName;
  final int minutesAfterPrayer;
  final bool isCompleted;
  final DateTime createdAt;

  PrayerTask({
    required this.id,
    required this.title,
    this.description,
    required this.prayerName,
    required this.minutesAfterPrayer,
    this.isCompleted = false,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  /// تحويل إلى JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'prayerName': prayerName,
      'minutesAfterPrayer': minutesAfterPrayer,
      'isCompleted': isCompleted,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  /// إنشاء من JSON
  factory PrayerTask.fromJson(Map<String, dynamic> json) {
    return PrayerTask(
      id: json['id'],
      title: json['title'],
      description: json['description'],
      prayerName: json['prayerName'],
      minutesAfterPrayer: json['minutesAfterPrayer'],
      isCompleted: json['isCompleted'] ?? false,
      createdAt: DateTime.parse(json['createdAt']),
    );
  }

  /// نسخ المهمة مع تعديلات
  PrayerTask copyWith({
    String? title,
    String? description,
    bool? isCompleted,
  }) {
    return PrayerTask(
      id: id,
      title: title ?? this.title,
      description: description ?? this.description,
      prayerName: prayerName,
      minutesAfterPrayer: minutesAfterPrayer,
      isCompleted: isCompleted ?? this.isCompleted,
      createdAt: createdAt,
    );
  }
}

/// خدمة إدارة المهام المرتبطة بالصلاة
class TaskService {
  static const String _tasksKey = 'prayer_tasks';

  /// الحصول على جميع المهام
  static Future<List<PrayerTask>> getAllTasks() async {
    final prefs = await SharedPreferences.getInstance();
    final tasksJson = prefs.getString(_tasksKey);
    
    if (tasksJson == null) return [];
    
    final List<dynamic> tasksList = json.decode(tasksJson);
    return tasksList.map((json) => PrayerTask.fromJson(json)).toList();
  }

  /// حفظ مهمة جديدة
  static Future<void> saveTask(PrayerTask task) async {
    final tasks = await getAllTasks();
    tasks.add(task);
    await _saveAllTasks(tasks);
  }

  /// تحديث مهمة
  static Future<void> updateTask(PrayerTask updatedTask) async {
    final tasks = await getAllTasks();
    final index = tasks.indexWhere((t) => t.id == updatedTask.id);
    
    if (index != -1) {
      tasks[index] = updatedTask;
      await _saveAllTasks(tasks);
    }
  }

  /// حذف مهمة
  static Future<void> deleteTask(String taskId) async {
    final tasks = await getAllTasks();
    tasks.removeWhere((t) => t.id == taskId);
    await _saveAllTasks(tasks);
  }

  /// تحديد مهمة كمكتملة
  static Future<void> completeTask(String taskId) async {
    final tasks = await getAllTasks();
    final index = tasks.indexWhere((t) => t.id == taskId);
    
    if (index != -1) {
      tasks[index] = tasks[index].copyWith(isCompleted: true);
      await _saveAllTasks(tasks);
    }
  }

  /// الحصول على مهام صلاة محددة
  static Future<List<PrayerTask>> getTasksForPrayer(String prayerName) async {
    final tasks = await getAllTasks();
    return tasks.where((t) => t.prayerName == prayerName).toList();
  }

  /// الحصول على المهام غير المكتملة
  static Future<List<PrayerTask>> getPendingTasks() async {
    final tasks = await getAllTasks();
    return tasks.where((t) => !t.isCompleted).toList();
  }

  /// حفظ جميع المهام
  static Future<void> _saveAllTasks(List<PrayerTask> tasks) async {
    final prefs = await SharedPreferences.getInstance();
    final tasksJson = json.encode(tasks.map((t) => t.toJson()).toList());
    await prefs.setString(_tasksKey, tasksJson);
  }

  /// إنشاء ID فريد
  static String generateId() {
    return DateTime.now().millisecondsSinceEpoch.toString();
  }
}
