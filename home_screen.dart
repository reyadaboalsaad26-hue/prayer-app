import 'package:flutter/material.dart';
import 'dart:async';
import '../services/prayer_times_service.dart';
import '../services/location_service.dart';
import '../services/notification_service.dart';
import '../services/silent_mode_service.dart';

/// الشاشة الرئيسية لعرض مواقيت الصلاة
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  PrayerTimes? _prayerTimes;
  Duration _timeToNextPrayer = Duration.zero;
  Timer? _countdownTimer;
  bool _isLoading = true;
  bool _isSilentMode = false;

  @override
  void initState() {
    super.initState();
    _initializeApp();
  }

  Future<void> _initializeApp() async {
    await NotificationService.initialize();
    await SilentModeService.initialize();
    await _loadPrayerTimes();

    // بدء العداد التنازلي
    _startCountdown();
  }

  Future<void> _loadPrayerTimes() async {
    final location = await LocationService.getLocation();
    final now = DateTime.now();

    setState(() {
      _prayerTimes = PrayerTimesService.calculate(
        latitude: location.latitude,
        longitude: location.longitude,
        date: now,
      );
      _isLoading = false;
    });
  }

  void _startCountdown() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _updateCountdown(),
    );
  }

  void _updateCountdown() {
    if (_prayerTimes == null) return;

    final nextPrayer = _prayerTimes!.nextPrayer;
    final now = DateTime.now();
    final difference = nextPrayer.time.difference(now);

    setState(() {
      _timeToNextPrayer = difference.isNegative ? Duration.zero : difference;
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFF1A1A2E),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            children: [
              _buildHeader(),
              const SizedBox(height: 30),
              _buildNextPrayerCountdown(),
              const SizedBox(height: 30),
              _buildPrayerTimesList(),
              const SizedBox(height: 20),
              _buildSilentModeToggle(),
            ],
          ),
        ),
      ),
    );
  }

  /// بناء الرأس
  Widget _buildHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text(
          'مواقيت الصلاة',
          style: TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
        IconButton(
          icon: const Icon(Icons.settings, color: Colors.white),
          onPressed: () {
            // فتح إعدادات التطبيق
          },
        ),
      ],
    );
  }

  /// بناء عداد تنازلي الصلاة القادمة
  Widget _buildNextPrayerCountdown() {
    final nextPrayer = _prayerTimes?.nextPrayer;
    
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF6C63FF), Color(0xFF3F3D91)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6C63FF).withOpacity(0.3),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: [
          Text(
            'الصلاة القادمة',
            style: TextStyle(
              color: Colors.white.withOpacity(0.8),
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            nextPrayer?.name ?? '--',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 32,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 15),
          Text(
            _formatDuration(_timeToNextPrayer),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 48,
              fontWeight: FontWeight.w300,
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            nextPrayer != null
                ? '${nextPrayer.time.hour.toString().padLeft(2, '0')}:${nextPrayer.time.minute.toString().padLeft(2, '0')}'
                : '--:--',
            style: TextStyle(
              color: Colors.white.withOpacity(0.7),
              fontSize: 18,
            ),
          ),
        ],
      ),
    );
  }

  /// بناء قائمة مواقيت الصلاة
  Widget _buildPrayerTimesList() {
    if (_prayerTimes == null) return const SizedBox();

    final prayers = [
      _PrayerItem(name: 'الفجر', time: _prayerTimes!.fajr, icon: Icons.nightlight_round),
      _PrayerItem(name: 'الشروق', time: _prayerTimes!.sunrise, icon: Icons.wb_sunny),
      _PrayerItem(name: 'الظهر', time: _prayerTimes!.dhuhr, icon: Icons.wb_sunny_outlined),
      _PrayerItem(name: 'العصر', time: _prayerTimes!.asr, icon: Icons.wb_cloudy),
      _PrayerItem(name: 'المغرب', time: _prayerTimes!.maghrib, icon: Icons.wb_twilight),
      _PrayerItem(name: 'العشاء', time: _prayerTimes!.isha, icon: Icons.nights_stay),
    ];

    return Expanded(
      child: ListView.builder(
        itemCount: prayers.length,
        itemBuilder: (context, index) {
          final prayer = prayers[index];
          final isNext = _prayerTimes!.nextPrayer.name == prayer.name;
          
          return _buildPrayerItem(prayer, isNext);
        },
      ),
    );
  }

  /// بناء عنصر صلاة
  Widget _buildPrayerItem(_PrayerItem prayer, bool isNext) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
      decoration: BoxDecoration(
        color: isNext
            ? const Color(0xFF6C63FF).withOpacity(0.2)
            : Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(15),
        border: isNext
            ? Border.all(color: const Color(0xFF6C63FF), width: 2)
            : null,
      ),
      child: Row(
        children: [
          Icon(prayer.icon, color: Colors.white70, size: 28),
          const SizedBox(width: 15),
          Text(
            prayer.name,
            style: TextStyle(
              color: isNext ? const Color(0xFF6C63FF) : Colors.white,
              fontSize: 18,
              fontWeight: isNext ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          const Spacer(),
          Text(
            '${prayer.time.hour.toString().padLeft(2, '0')}:${prayer.time.minute.toString().padLeft(2, '0')}',
            style: TextStyle(
              color: isNext ? const Color(0xFF6C63FF) : Colors.white70,
              fontSize: 18,
              fontWeight: isNext ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  /// بناء زر تبديل الوضع الصامت
  Widget _buildSilentModeToggle() {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(
                _isSilentMode ? Icons.volume_off : Icons.volume_up,
                color: _isSilentMode ? const Color(0xFF6C63FF) : Colors.white70,
              ),
              const SizedBox(width: 15),
              Text(
                'الوضع الصامت التلقائي',
                style: TextStyle(
                  color: _isSilentMode ? const Color(0xFF6C63FF) : Colors.white,
                  fontSize: 16,
                ),
              ),
            ],
          ),
          Switch(
            value: _isSilentMode,
            onChanged: (value) async {
              await SilentModeService.toggleSilentMode();
              setState(() {
                _isSilentMode = value;
              });
            },
            activeColor: const Color(0xFF6C63FF),
          ),
        ],
      ),
    );
  }

  /// تنسيق المدة الزمنية
  String _formatDuration(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);

    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }
}

/// نموذج عنصر الصلاة
class _PrayerItem {
  final String name;
  final DateTime time;
  final IconData icon;

  _PrayerItem({required this.name, required this.time, required this.icon});
}
