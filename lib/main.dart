import 'dart:async';
import 'package:flutter/material.dart';

void main() {
  runApp(const LELESmartApp());
}

class LELESmartApp extends StatelessWidget {
  const LELESmartApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LELESmart',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF0A7AFF),
        scaffoldBackgroundColor: const Color(0xFFE0EEFF),
        fontFamily: 'Poppins',
      ),
      home: const MainDashboardPage(),
    );
  }
}

enum FeedingScheduleMode { fixedTime, every4Hours }

class MainDashboardPage extends StatefulWidget {
  const MainDashboardPage({super.key});
  @override
  State<MainDashboardPage> createState() => _MainDashboardPageState();
}

class _MainDashboardPageState extends State<MainDashboardPage> {
  final PageController _pageController = PageController();
  int _currentTabIndex = 0;
  int unreadNotifications = 1;

  // ── Clock & Date ──
  late DateTime _now;
  Timer? _clockTicker;
  bool _isConnected = true; // simulasi koneksi

  double waterTemp = 27.5;
  final double idealMinTemp = 26.0;
  final double idealMaxTemp = 30.0;
  bool isHeaterOn = false;

  bool isFeedingEnabled = true;
  FeedingScheduleMode feedingMode = FeedingScheduleMode.fixedTime;
  TimeOfDay fixedFeedingTime = const TimeOfDay(hour: 8, minute: 0);
  final int intervalHours = 4;
  Duration intervalRemaining = const Duration(hours: 4);
  Timer? _feedingTicker;

  double lightPercent = 70.0;
  final int luxValue = 78000;
  bool isParanetClosing = true;

  double ammoniaPpm = 1.80;
  final double ammoniaSafeLimit = 5.00;

  int detectedCount = 120;
  double avgLengthCm = 8.50;
  double avgAreaCm2 = 0.72;
  String dominantGrade = 'Ukuran Baik';

  bool get isTempNormal => waterTemp >= idealMinTemp && waterTemp <= idealMaxTemp;
  bool get isAmmoniaSafe => ammoniaPpm < ammoniaSafeLimit;

  String get formattedLux {
    if (luxValue >= 1000) return '${(luxValue / 1000).round()}k Lux';
    return '$luxValue Lux';
  }

  String get formattedFeedingDisplay {
    if (feedingMode == FeedingScheduleMode.fixedTime) {
      final h = fixedFeedingTime.hour.toString().padLeft(2, '0');
      final m = fixedFeedingTime.minute.toString().padLeft(2, '0');
      return '$h.$m';
    }
    final h = intervalRemaining.inHours.toString().padLeft(2, '0');
    final m = (intervalRemaining.inMinutes % 60).toString().padLeft(2, '0');
    return '$h.$m';
  }

  String get feedingHelperText {
    if (!isFeedingEnabled) return 'Jadwal pakan otomatis sedang dimatikan (OFF).';
    if (feedingMode == FeedingScheduleMode.fixedTime) {
      final h = fixedFeedingTime.hour.toString().padLeft(2, '0');
      final m = fixedFeedingTime.minute.toString().padLeft(2, '0');
      return 'Pakan akan terbuka pada pukul $h.$m';
    }
    return 'Pakan otomatis berulang tiap ${intervalHours}j.';
  }

  @override
  void initState() {
    super.initState();
    _now = DateTime.now();
    _clockTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
    _startFeedingTicker();
  }

  @override
  void dispose() {
    _clockTicker?.cancel();
    _feedingTicker?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  void _startFeedingTicker() {
    _feedingTicker?.cancel();
    _feedingTicker = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!mounted || !isFeedingEnabled) return;
      if (feedingMode == FeedingScheduleMode.every4Hours) {
        setState(() {
          if (intervalRemaining > const Duration(minutes: 1)) {
            intervalRemaining -= const Duration(minutes: 1);
          } else {
            intervalRemaining = Duration(hours: intervalHours);
          }
        });
      }
    });
  }

  void _onTabSelected(int index) {
    setState(() {
      _currentTabIndex = index;
      if (index == 2 && unreadNotifications > 0) unreadNotifications = 0;
    });
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _pickFixedFeedingTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: fixedFeedingTime,
    );
    if (picked != null) {
      setState(() {
        fixedFeedingTime = picked;
        feedingMode = FeedingScheduleMode.fixedTime;
        isFeedingEnabled = true;
      });
    }
  }

  void _simulateYoloInference() {
    setState(() {
      detectedCount = 120;
      avgLengthCm = 8.50;
      avgAreaCm2 = 0.72;
      dominantGrade = 'Ukuran Baik';
    });
  }

  // ─────────────────────────────────────────────
  // BUILD
  // ─────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE0EEFF),
      body: PageView(
        controller: _pageController,
        onPageChanged: (index) {
          setState(() {
            _currentTabIndex = index;
            if (index == 2 && unreadNotifications > 0) unreadNotifications = 0;
          });
        },
        children: [
          _buildHomePage(),
          _buildScanLelePage(),
          _buildNotificationPage(),
        ],
      ),
      bottomNavigationBar: _buildBottomBar(),
    );
  }

  // ─────────────────────────────────────────────
  // TAB 0: HOME
  // ─────────────────────────────────────────────
  Widget _buildHomePage() {
    return SingleChildScrollView(
      child: Column(
        children: [
          _buildHeaderWithSuhu(),
          // SizedBox 50 untuk ruang card yang overlap
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 62, 14, 24),
            child: Column(
              children: [
                // Jam Pakan & Intensitas — tinggi IntrinsicHeight agar sama
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: _buildJamPakanCard()),
                      const SizedBox(width: 10),
                      Expanded(child: _buildIntensitasCahayaCard()),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _buildAmmoniaCard(),
                const SizedBox(height: 12),
                _buildRingkasanStatusCard(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- Header + Suhu Air overlay ---
  Widget _buildHeaderWithSuhu() {
    final hh = _now.hour.toString().padLeft(2, '0');
    final mm = _now.minute.toString().padLeft(2, '0');
    final ss = _now.second.toString().padLeft(2, '0');
    const days = ['Minggu', 'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu'];
    const months = ['Jan','Feb','Mar','Apr','Mei','Jun','Jul','Agu','Sep','Okt','Nov','Des'];
    final dayName = days[_now.weekday % 7];
    final dateStr = '$dayName, ${_now.day} ${months[_now.month - 1]} ${_now.year}';

    return Stack(
      clipBehavior: Clip.none,
      children: [
        SizedBox(
          width: double.infinity,
          height: 240,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                'assets/images/lele_bg.png',
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
                errorBuilder: (_, __, ___) => Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF0A4DA2), Color(0xFF0284C7)],
                    ),
                  ),
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Logo kiri
                      Expanded(
                        child: Image.asset(
                          'assets/images/logoteks.png',
                          height: 50,
                          fit: BoxFit.contain,
                          alignment: Alignment.centerLeft,
                          errorBuilder: (_, __, ___) => const Text(
                            'Lele Smart',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 32,
                                fontWeight: FontWeight.w900),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      // Jam + koneksi kanan
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Indikator koneksi (menggantikan settings)
                          GestureDetector(
                            onTap: () => setState(() => _isConnected = !_isConnected),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.22),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: Colors.white.withValues(alpha: 0.20)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: _isConnected ? const Color(0xFF4ADE80) : const Color(0xFFFF6B6B),
                                      shape: BoxShape.circle,
                                      boxShadow: _isConnected
                                          ? [BoxShadow(color: const Color(0xFF4ADE80).withValues(alpha: 0.7), blurRadius: 6, spreadRadius: 1)]
                                          : [],
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    _isConnected ? 'Terhubung' : 'Offline',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          // Jam digital + tanggal
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.26),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.baseline,
                                  textBaseline: TextBaseline.alphabetic,
                                  children: [
                                    Text(
                                      '$hh:$mm',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 26,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 2.0,
                                        height: 1.0,
                                      ),
                                    ),
                                    const SizedBox(width: 3),
                                    Text(
                                      ':$ss',
                                      style: TextStyle(
                                        color: Colors.white.withValues(alpha: 0.60),
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                        letterSpacing: 1.0,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  dateStr,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.75),
                                    fontSize: 10,
                                    fontWeight: FontWeight.w500,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        // Card Suhu Air overlap
        Positioned(
          bottom: -50,
          left: 14,
          right: 14,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFF),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 16,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: const BoxDecoration(
                    color: Color(0xFFD6EBFF),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.thermostat_rounded, color: Color(0xFF0A7AFF), size: 36),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Suhu Air',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF6B7280))),
                      const SizedBox(height: 2),
                      Text(
                        '${waterTemp.toStringAsFixed(1)}\u00b0 C',
                        style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: Color(0xFF1E293B), height: 1.1),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: isTempNormal ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.check_circle, size: 13, color: Colors.white),
                            const SizedBox(width: 4),
                            Text(
                              isTempNormal ? 'Normal' : 'Alert',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Container(width: 1, height: 60, color: const Color(0xFFE2E8F0), margin: const EdgeInsets.symmetric(horizontal: 14)),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: const [
                        Icon(Icons.thermostat_outlined, size: 15, color: Color(0xFF6B7280)),
                        SizedBox(width: 4),
                        Text('Rentang Ideal', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Color(0xFF6B7280))),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${idealMinTemp.toStringAsFixed(0)} - ${idealMaxTemp.toStringAsFixed(0)}\u00b0C',
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF1E293B)),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(color: const Color(0xFFE8EAED), borderRadius: BorderRadius.circular(8)),
                      child: Text('Heater : ${isHeaterOn ? 'ON' : 'OFF'}',
                          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Color(0xFF6B7280))),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ─── Card Jam Pakan ───
  Widget _buildJamPakanCard() {
    final isFixed = feedingMode == FeedingScheduleMode.fixedTime;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _iconBox(
                icon: Icons.set_meal_rounded,
                iconColor: const Color(0xFF0A7AFF),
                bg: const Color(0xFFD6EBFF),
              ),
              const Spacer(),
              Transform.scale(
                scale: 0.82,
                child: Switch(
                  value: isFeedingEnabled,
                  activeThumbColor: Colors.white,
                  activeTrackColor: const Color(0xFF0A7AFF),
                  inactiveThumbColor: Colors.white,
                  inactiveTrackColor: const Color(0xFFD1D5DB),
                  onChanged: (val) => setState(() => isFeedingEnabled = val),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text('Jam Pakan Otomatis',
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1E293B))),
          const SizedBox(height: 4),
          GestureDetector(
            onTap: isFixed ? _pickFixedFeedingTime : null,
            child: Row(
              children: [
                Text(
                  formattedFeedingDisplay,
                  style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      height: 1.1,
                      color: isFeedingEnabled
                          ? const Color(0xFF1E293B)
                          : const Color(0xFF9CA3AF)),
                ),
                if (isFixed) ...[
                  const SizedBox(width: 6),
                  const Icon(Icons.edit_rounded,
                      size: 15, color: Color(0xFF0A7AFF)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _toggleBtn('Jam Tetap', isFixed, () {
                setState(() {
                  feedingMode = FeedingScheduleMode.fixedTime;
                  isFeedingEnabled = true;
                });
              })),
              const SizedBox(width: 6),
              Expanded(child: _toggleBtn('Tiap 4j', !isFixed, () {
                setState(() {
                  feedingMode = FeedingScheduleMode.every4Hours;
                  intervalRemaining = Duration(hours: intervalHours);
                  isFeedingEnabled = true;
                });
              })),
            ],
          ),
          const SizedBox(height: 8),
          Text(feedingHelperText,
              style: const TextStyle(
                  fontSize: 10, color: Color(0xFF9CA3AF), height: 1.4)),
        ],
      ),
    );
  }

  // ─── Card Intensitas Cahaya ───
  Widget _buildIntensitasCahayaCard() {
    final progress = (lightPercent / 100.0).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(color: const Color(0xFFFFF4D6)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _iconBox(
            icon: Icons.lightbulb_rounded,
            iconColor: const Color(0xFFF59E0B),
            bg: const Color(0xFFFEF3C7),
          ),
          const SizedBox(height: 10),
          const Text('Intensitas Cahaya',
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1E293B))),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: const Color(0xFFE2E8F0),
              valueColor:
                  const AlwaysStoppedAnimation<Color>(Color(0xFFF59E0B)),
            ),
          ),
          const SizedBox(height: 10),
          Text('${lightPercent.round()}%',
              style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF1E293B),
                  height: 1.1)),
          const SizedBox(height: 8),
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                    color: Color(0xFF10B981), shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Paranet : ${isParanetClosing ? 'ON (Menutup)' : 'OFF'}',
                  style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF1E293B)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ─── Card Ammonia ───
  Widget _buildAmmoniaCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isAmmoniaSafe
            ? const Color(0xFFE8F9F0)
            : const Color(0xFFFFF0F0),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isAmmoniaSafe
              ? const Color(0xFF86EFAC)
              : const Color(0xFFFCA5A5),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Icon flask
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: isAmmoniaSafe
                      ? const Color(0xFFD1FAE5)
                      : const Color(0xFFFFF0C2),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: isAmmoniaSafe
                    ? const Icon(Icons.science_outlined,
                        color: Color(0xFF10B981), size: 32)
                    : Stack(
                        alignment: Alignment.center,
                        children: const [
                          Icon(Icons.science,
                              color: Color(0xFFEAB308), size: 34),
                          Positioned(
                            bottom: 4,
                            right: 4,
                            child: Icon(Icons.warning_rounded,
                                color: Color(0xFFEF4444), size: 18),
                          ),
                        ],
                      ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Ammonia Level',
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1E293B))),
                    const SizedBox(height: 4),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          ammoniaPpm.toStringAsFixed(2),
                          style: TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.w800,
                              height: 1.0,
                              color: isAmmoniaSafe
                                  ? const Color(0xFF10B981)
                                  : const Color(0xFFEF4444)),
                        ),
                        const SizedBox(width: 6),
                        Text('ppm',
                            style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: isAmmoniaSafe
                                    ? const Color(0xFF10B981)
                                    : const Color(0xFFEF4444))),
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: isAmmoniaSafe
                                ? const Color(0xFF10B981)
                                : const Color(0xFFEF4444),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isAmmoniaSafe
                                    ? Icons.check_circle
                                    : Icons.error_rounded,
                                color: Colors.white,
                                size: 12,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                isAmmoniaSafe ? 'Normal' : 'Tinggi',
                                style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              // Signal bar
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List.generate(5, (i) {
                  final h = 8.0 + (i * 5.0);
                  final active = isAmmoniaSafe ? i == 0 : i >= 2;
                  return Container(
                    width: 6,
                    height: h,
                    margin: const EdgeInsets.only(left: 3),
                    decoration: BoxDecoration(
                      color: active
                          ? (isAmmoniaSafe
                              ? const Color(0xFF10B981)
                              : const Color(0xFFEF4444))
                          : const Color(0xFFE2E8F0),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  );
                }),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: isAmmoniaSafe
                  ? const Color(0xFFD1FAE5)
                  : const Color(0xFFFEE2E2),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: isAmmoniaSafe
                        ? const Color(0xFF10B981)
                        : const Color(0xFFEF4444),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isAmmoniaSafe ? Icons.check : Icons.warning_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isAmmoniaSafe
                            ? 'Ammonia Normal'
                            : 'Ammonia Terlalu Tinggi!',
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: isAmmoniaSafe
                                ? const Color(0xFF10B981)
                                : const Color(0xFFEF4444)),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isAmmoniaSafe
                            ? 'Segera ganti jika level ammonia air kolam tinggi'
                            : 'Segera ganti air kolam untuk menurunkan amonia',
                        style: TextStyle(
                            fontSize: 11,
                            color: isAmmoniaSafe
                                ? const Color(0xFF059669)
                                : const Color(0xFFDC2626)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─── Card Ringkasan Status ───
  Widget _buildRingkasanStatusCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Icon(Icons.bar_chart_rounded,
                  color: Color(0xFF0A7AFF), size: 20),
              SizedBox(width: 8),
              Text('Ringkasan Status',
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1E293B))),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _buildStatusItem(
                  iconWidget: const Icon(Icons.thermostat_rounded,
                      color: Color(0xFF0A7AFF), size: 24),
                  iconBg: const Color(0xFFD6EBFF),
                  title: 'Suhu Air',
                  value: '${waterTemp.toStringAsFixed(1)}\u00b0C',
                  status: isTempNormal ? 'Normal' : 'Alert',
                  statusColor: isTempNormal
                      ? const Color(0xFF10B981)
                      : const Color(0xFFEF4444),
                  showCheck: isTempNormal,
                ),
              ),
              _vDivider(),
              Expanded(
                child: _buildStatusItem(
                  iconWidget: const Icon(Icons.wb_sunny_rounded,
                      color: Color(0xFFF59E0B), size: 24),
                  iconBg: const Color(0xFFFEF3C7),
                  title: 'Cahaya',
                  value: '${lightPercent.round()}%',
                  status: 'Paranet : ON',
                  statusColor: const Color(0xFF10B981),
                  showCheck: true,
                ),
              ),
              _vDivider(),
              Expanded(
                child: _buildStatusItem(
                  iconWidget: const Icon(Icons.set_meal_rounded,
                      color: Color(0xFF0A7AFF), size: 24),
                  iconBg: const Color(0xFFD6EBFF),
                  title: 'Pakan',
                  value: formattedFeedingDisplay,
                  status: isFeedingEnabled ? 'Aktif' : 'Nonaktif',
                  statusColor: isFeedingEnabled
                      ? const Color(0xFF10B981)
                      : const Color(0xFF64748B),
                  showCheck: isFeedingEnabled,
                ),
              ),
              _vDivider(),
              Expanded(
                child: _buildStatusItem(
                  iconWidget: const Icon(Icons.science_outlined,
                      color: Color(0xFF10B981), size: 24),
                  iconBg: const Color(0xFFD1FAE5),
                  title: 'Amonia',
                  value: '${ammoniaPpm.toStringAsFixed(2)}ppm',
                  status: isAmmoniaSafe ? 'Normal' : 'Tinggi',
                  statusColor: isAmmoniaSafe
                      ? const Color(0xFF10B981)
                      : const Color(0xFFEF4444),
                  showCheck: isAmmoniaSafe,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _vDivider() => Container(
        width: 1,
        height: 90,
        color: const Color(0xFFE2E8F0),
        margin: const EdgeInsets.symmetric(horizontal: 4),
      );

  Widget _buildStatusItem({
    required Widget iconWidget,
    required Color iconBg,
    required String title,
    required String value,
    required String status,
    required Color statusColor,
    required bool showCheck,
  }) {
    return Column(
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                  color: iconBg, borderRadius: BorderRadius.circular(12)),
              child: Center(child: iconWidget),
            ),
            if (showCheck)
              Positioned(
                top: -4,
                right: -4,
                child: Container(
                  width: 16,
                  height: 16,
                  decoration: const BoxDecoration(
                      color: Color(0xFF10B981), shape: BoxShape.circle),
                  child: const Icon(Icons.check,
                      color: Colors.white, size: 10),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(title,
            textAlign: TextAlign.center,
            style: const TextStyle(
                fontSize: 10,
                color: Color(0xFF6B7280),
                fontWeight: FontWeight.w500)),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(value,
              style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1E293B))),
        ),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.check_circle, size: 10, color: statusColor),
              const SizedBox(width: 2),
              Text(status,
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: statusColor)),
            ],
          ),
        ),
      ],
    );
  }

  // ─────────────────────────────────────────────
  // TAB 1: SCAN LELE
  // ─────────────────────────────────────────────
  Widget _buildScanLelePage() {
    return SingleChildScrollView(
      child: Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              // Header gambar penuh — alignment top agar bagian atas lele terlihat
              SizedBox(
                width: double.infinity,
                height: 220,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      'assets/images/lele_bg.png',
                      fit: BoxFit.cover,
                      alignment: Alignment.topCenter,
                      errorBuilder: (_, __, ___) => Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xFF0A4DA2), Color(0xFF0284C7)],
                          ),
                        ),
                      ),
                    ),
                    // Logo + settings
                    SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Image.asset(
                              'assets/images/logoteks.png',
                              height: 50,
                              fit: BoxFit.contain,
                              errorBuilder: (_, __, ___) => const Text(
                                'Lele Smart',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 32,
                                    fontWeight: FontWeight.w900),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.22),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.40)),
                              ),
                              child: const Icon(Icons.settings_outlined,
                                  color: Colors.white, size: 24),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Card preview scan overlap ke atas gambar
              Positioned(
                bottom: -130,
                left: 14,
                right: 14,
                child: Container(
                  width: double.infinity,
                  height: 260,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFF),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.06),
                        blurRadius: 16,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Stack(
                      children: [
                        // Pola checkerboard
                        CustomPaint(
                          painter: _CheckerboardPainter(),
                          child: const SizedBox.expand(),
                        ),
                        // Icon scan di tengah dalam circle biru
                        Center(
                          child: Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              color: const Color(0xFF90CAF9).withValues(alpha: 0.85),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.crop_free_rounded,
                              color: Colors.white,
                              size: 32,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          // Konten bawah
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 144, 14, 24),
            child: Column(
              children: [
                const SizedBox(height: 14),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _buildMetricBox(
                            label: 'Jumlah',
                            value: '$detectedCount ekor',
                            icon: Icons.set_meal_rounded),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildMetricBox(
                            label: 'Rata Panjang',
                            value: '${avgLengthCm.toStringAsFixed(2)} cm',
                            icon: Icons.straighten_rounded),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildMetricBox(
                            label: 'Rata Luas',
                            value: '${avgAreaCm2.toStringAsFixed(2)} cm\u00b2',
                            icon: Icons.crop_free_rounded),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                  decoration: _cardDecoration(),
                  child: Row(
                    children: [
                      const Icon(Icons.emoji_events_rounded,
                          color: Color(0xFFF59E0B), size: 36),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Grade Bibit Dominan',
                                style: TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF6B7280),
                                    fontWeight: FontWeight.w500)),
                            const SizedBox(height: 2),
                            Text(dominantGrade,
                                style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF0A7AFF))),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFFD1FAE5),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            Icon(Icons.check_circle,
                                size: 14, color: Color(0xFF10B981)),
                            SizedBox(width: 4),
                            Text('Sesuai Standar',
                                style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF10B981))),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton.icon(
                    onPressed: _simulateYoloInference,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0A7AFF),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                    ),
                    icon: const Icon(Icons.crop_free_rounded, size: 20),
                    label: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: const [
                        Text('Scan Ulang',
                            style: TextStyle(
                                fontSize: 15, fontWeight: FontWeight.w700)),
                        SizedBox(width: 6),
                        Icon(Icons.refresh_rounded, size: 18),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricBox(
      {required String label,
      required String value,
      required IconData icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFD6EBFF),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(
                color: Color(0xFFB3DBFF), shape: BoxShape.circle),
            child: Icon(icon, color: const Color(0xFF0A7AFF), size: 24),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF6B7280),
                        fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(value,
                      style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF1E293B))),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────
  // TAB 2: NOTIFICATION
  // ─────────────────────────────────────────────
  Widget _buildNotificationPage() {
    final notifs = [
      _NotifItem(
          title: 'Log Notifikasi Sistem',
          body: 'Suhu 27.5\u00b0C Normal  \u2013  Amonia 1.80 ppm Aman',
          time: '34 Menit lalu'),
      _NotifItem(
          title: 'Log Notifikasi Sistem',
          body: 'Suhu 27.5\u00b0C Normal  \u2013  Amonia 1.80 ppm Aman',
          time: '54 Menit lalu'),
    ];
    return SafeArea(
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
        itemCount: notifs.length,
        itemBuilder: (context, i) {
          final n = notifs[i];
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: _cardDecoration(),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD6EBFF),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.notifications_active_rounded,
                      color: Color(0xFF0A7AFF), size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(n.title,
                          style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF1E293B))),
                      const SizedBox(height: 3),
                      Text(n.body,
                          style: const TextStyle(
                              fontSize: 12, color: Color(0xFF6B7280))),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(n.time,
                    style: const TextStyle(
                        fontSize: 10,
                        color: Color(0xFF9CA3AF),
                        fontWeight: FontWeight.w500)),
              ],
            ),
          );
        },
      ),
    );
  }

  // ─────────────────────────────────────────────
  // BOTTOM BAR
  // ─────────────────────────────────────────────
  Widget _buildBottomBar() {
    const activeColor = Color(0xFF0A7AFF);
    const inactiveColor = Color(0xFF9CA3AF);
    final items = [
      _NavItem(icon: Icons.home_outlined, activeIcon: Icons.home, label: 'Home', badge: 0),
      _NavItem(icon: Icons.crop_free_rounded, activeIcon: Icons.crop_free_rounded, label: 'Scan Lele', badge: 0),
      _NavItem(icon: Icons.notifications_outlined, activeIcon: Icons.notifications, label: 'Notifikasi', badge: unreadNotifications),
    ];
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 68,
          child: Row(
            children: List.generate(items.length, (index) {
              final item = items[index];
              final isSelected = _currentTabIndex == index;
              final color = isSelected ? activeColor : inactiveColor;
              Widget iconW = Icon(
                isSelected ? item.activeIcon : item.icon,
                size: 26,
                color: color,
              );
              if (item.badge > 0) {
                iconW = Badge(
                  backgroundColor: const Color(0xFFEF4444),
                  textColor: Colors.white,
                  label: Text('${item.badge}',
                      style: const TextStyle(
                          fontSize: 10, fontWeight: FontWeight.bold)),
                  child: iconW,
                );
              }
              return Expanded(
                child: InkWell(
                  onTap: () => _onTabSelected(index),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      iconW,
                      const SizedBox(height: 4),
                      Text(item.label,
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: isSelected
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              color: color)),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────
  // HELPERS
  // ─────────────────────────────────────────────
  BoxDecoration _cardDecoration({Color? color}) {
    return BoxDecoration(
      color: color ?? const Color(0xFFF8FAFF),
      borderRadius: BorderRadius.circular(20),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.06),
          blurRadius: 16,
          offset: const Offset(0, 2),
        ),
      ],
    );
  }

  Widget _iconBox(
      {required IconData icon,
      required Color iconColor,
      required Color bg}) {
    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
          color: bg, borderRadius: BorderRadius.circular(14)),
      child: Icon(icon, color: iconColor, size: 28),
    );
  }

  Widget _toggleBtn(String label, bool active, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: active ? const Color(0xFF0A7AFF) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: active
                ? const Color(0xFF0A7AFF)
                : const Color(0xFFD1D5DB),
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : const Color(0xFF6B7280),
          ),
        ),
      ),
    );
  }
}

class _NavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final int badge;
  const _NavItem({required this.icon, required this.activeIcon, required this.label, required this.badge});
}

class _NotifItem {
  final String title;
  final String body;
  final String time;
  const _NotifItem({required this.title, required this.body, required this.time});
}

// Painter untuk pola checkerboard (kotak-kotak transparan)
class _CheckerboardPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const tileSize = 24.0;
    final paintLight = Paint()..color = const Color(0xFFE8E8E8);
    final paintDark = Paint()..color = const Color(0xFFD0D0D0);

    final cols = (size.width / tileSize).ceil();
    final rows = (size.height / tileSize).ceil();

    for (int row = 0; row < rows; row++) {
      for (int col = 0; col < cols; col++) {
        final isLight = (row + col) % 2 == 0;
        final rect = Rect.fromLTWH(
          col * tileSize,
          row * tileSize,
          tileSize,
          tileSize,
        );
        canvas.drawRect(rect, isLight ? paintLight : paintDark);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}



