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
        colorSchemeSeed: const Color(0xFF1D6CE6),
        scaffoldBackgroundColor: const Color(0xFFF3F7FC),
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

  // ==================== STATE SENSOR (RELATIF BACKEND) ====================
  // Sementara pakai nilai default frontend, nanti tinggal update via API / MQTT
  double waterTemp = 27.5;
  double idealMinTemp = 27.0;
  double idealMaxTemp = 30.0;
  bool isHeaterOn = false;

  // Jam Pakan Otomatis (ON/OFF + Jam Tetap / Tiap 4j)
  bool isFeedingEnabled = true;
  FeedingScheduleMode feedingMode = FeedingScheduleMode.fixedTime;
  TimeOfDay fixedFeedingTime = const TimeOfDay(hour: 8, minute: 0);
  int intervalHours = 4;
  Duration intervalRemaining = const Duration(hours: 4);
  Timer? _feedingTicker;

  // Intensitas Cahaya & Paranet
  double lightPercent = 70.0;
  int luxValue = 78000;
  bool isParanetClosing = true;

  // Ammonia Level
  double ammoniaPpm = 1.80;
  final double ammoniaSafeLimit = 5.00;

  // ==================== STATE SCAN GEODESIK YOLO (TAB HISTORY) ====================
  bool hasScanResult = false;
  int detectedCount = 0;
  double avgLengthCm = 0.00;
  double avgAreaCm2 = 0.00;
  String dominantGrade = 'Belum tersedia';

  bool get isTempNormal =>
      waterTemp >= idealMinTemp && waterTemp <= idealMaxTemp;

  bool get isAmmoniaSafe => ammoniaPpm < ammoniaSafeLimit;

  String get formattedLux {
    if (luxValue >= 1000) {
      final k = (luxValue / 1000).round();
      return '${k}k Lux';
    }
    return '$luxValue Lux';
  }

  String get formattedFeedingDisplay {
    if (feedingMode == FeedingScheduleMode.fixedTime) {
      final h = fixedFeedingTime.hour.toString().padLeft(2, '0');
      final m = fixedFeedingTime.minute.toString().padLeft(2, '0');
      return '$h.$m';
    } else {
      final h = intervalRemaining.inHours.toString().padLeft(2, '0');
      final m = (intervalRemaining.inMinutes % 60).toString().padLeft(2, '0');
      return '$h.$m';
    }
  }

  String get feedingHelperText {
    if (!isFeedingEnabled) {
      return 'Jadwal pakan otomatis sedang dimatikan (OFF).';
    }
    if (feedingMode == FeedingScheduleMode.fixedTime) {
      final h = fixedFeedingTime.hour.toString().padLeft(2, '0');
      final m = fixedFeedingTime.minute.toString().padLeft(2, '0');
      return 'Pakan akan terbuka pada pukul $h.$m';
    } else {
      return 'Pakan otomatis berulang tiap ${intervalHours}j.';
    }
  }

  @override
  void initState() {
    super.initState();
    _startFeedingTicker();
  }

  @override
  void dispose() {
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
      if (index == 2 && unreadNotifications > 0) {
        unreadNotifications = 0;
      }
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

  void _openGeodesicLabModal() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Lab Scan Geodesik YOLO (Tahap 3)',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Pilih sumber citra bibit lele untuk segmentasi YOLO & pengukuran panjang geodesik.',
                style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        _simulateYoloInference();
                      },
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.photo_library_outlined),
                      label: const Text('Galeri'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        _simulateYoloInference();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0284C7),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.camera_alt_outlined),
                      label: const Text('Kamera'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  void _simulateYoloInference() {
    setState(() {
      hasScanResult = true;
      detectedCount = 14;
      avgLengthCm = 6.85;
      avgAreaCm2 = 9.42;
      dominantGrade = 'Grade A (5 – 7 cm • Siap Tebar)';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PageView(
        controller: _pageController,
        onPageChanged: (index) {
          setState(() {
            _currentTabIndex = index;
            if (index == 2 && unreadNotifications > 0) {
              unreadNotifications = 0;
            }
          });
        },
        children: [
          _buildHomeMonitoringPage(),
          _buildHistoryScanYoloPage(),
          _buildNotificationPage(),
          _buildProfilePage(),
        ],
      ),
      bottomNavigationBar: _buildBottomBar(),
    );
  }

  // ==================== TAB 0: HOME (MONITORING KOLAM) ====================
  Widget _buildHomeMonitoringPage() {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
        child: Column(
          children: [
            _buildSuhuAirHeroCard(),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _buildJamPakanCard()),
                const SizedBox(width: 12),
                Expanded(child: _buildIntensitasCahayaCard()),
              ],
            ),
            const SizedBox(height: 12),
            _buildAmmoniaCard(),
            const SizedBox(height: 12),
            _buildRingkasanStatusCard(),
          ],
        ),
      ),
    );
  }

  // 1. Hero Card Suhu Air dengan Background Lele (Angka dinamis ikut backend)
  Widget _buildSuhuAirHeroCard() {
    return Container(
      width: double.infinity,
      height: 192,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0C4BA6).withValues(alpha: 0.18),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Layer 1: Gambar background kolam lele
            Image.asset(
              'assets/images/lele_bg.png',
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) {
                // Fallback gradasi biru kolam jika file gambar belum dimasukkan ke assets
                return Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFF0A4DA2),
                        Color(0xFF0284C7),
                        Color(0xFF0369A1),
                      ],
                    ),
                  ),
                );
              },
            ),

            // Layer 2: Scrim gelap tipis di kiri agar teks & angka putih tetap kontras di atas gambar
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  stops: const [0.0, 0.58, 1.0],
                  colors: [
                    const Color(0xFF062854).withValues(alpha: 0.72),
                    const Color(0xFF062854).withValues(alpha: 0.30),
                    Colors.transparent,
                  ],
                ),
              ),
            ),

            // Layer 3: Konten Data Suhu Dinamis
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Header baris atas: Icon Termometer + Label + Status Heater di pojok kanan atas
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.20),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.30),
                              ),
                            ),
                            child: const Icon(
                              Icons.thermostat_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Text(
                            'Water Temperature',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              shadows: [
                                Shadow(
                                  color: Colors.black38,
                                  blurRadius: 4,
                                  offset: Offset(0, 1),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      // Pill status Heater (bisa di-tap buat toggle)
                      GestureDetector(
                        onTap: () => setState(() => isHeaterOn = !isHeaterOn),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.38),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.25),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.circle,
                                size: 8,
                                color: isHeaterOn
                                    ? const Color(0xFFFB923C)
                                    : const Color(0xFFCBD5E1),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'Heater: ${isHeaterOn ? 'ON' : 'OFF'}',
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),

                  // Angka Suhu Besar (dinamis mengikuti variabel waterTemp)
                  Text(
                    '${waterTemp.toStringAsFixed(1)}°C',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 44,
                      fontWeight: FontWeight.w800,
                      height: 1.0,
                      letterSpacing: -0.5,
                      shadows: [
                        Shadow(
                          color: Colors.black45,
                          blurRadius: 8,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                  ),

                  // Badge Normal Range (27 - 30°C)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.36),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.22),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isTempNormal
                              ? Icons.check_circle_rounded
                              : Icons.warning_rounded,
                          color: isTempNormal
                              ? const Color(0xFF4ADE80)
                              : const Color(0xFFF87171),
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isTempNormal ? 'Normal Range' : 'Out of Range',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                height: 1.15,
                              ),
                            ),
                            Text(
                              '(${idealMinTemp.toStringAsFixed(0)} – ${idealMaxTemp.toStringAsFixed(0)}°C)',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 10.5,
                                height: 1.15,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildJamPakanCard() {
    final isFixed = feedingMode == FeedingScheduleMode.fixedTime;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F9FF),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFBAE6FD)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Expanded(
                child: Text(
                  'Jam Pakan\nOtomatis',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F172A),
                    height: 1.2,
                  ),
                ),
              ),
              Transform.scale(
                scale: 0.88,
                child: Switch(
                  value: isFeedingEnabled,
                  activeThumbColor: Colors.white,
                  activeTrackColor: const Color(0xFF0284C7),
                  onChanged: (val) => setState(() => isFeedingEnabled = val),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          GestureDetector(
            onTap: isFixed ? _pickFixedFeedingTime : null,
            child: Row(
              children: [
                Text(
                  formattedFeedingDisplay,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: isFeedingEnabled
                        ? const Color(0xFF0F172A)
                        : const Color(0xFF94A3B8),
                  ),
                ),
                if (isFixed) ...[
                  const SizedBox(width: 6),
                  const Icon(
                    Icons.edit_calendar_rounded,
                    size: 16,
                    color: Color(0xFF0284C7),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE0F2FE)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() {
                      feedingMode = FeedingScheduleMode.fixedTime;
                      isFeedingEnabled = true;
                    }),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      decoration: BoxDecoration(
                        color: isFixed
                            ? const Color(0xFF0284C7)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        'Jam Tetap',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: isFixed
                              ? Colors.white
                              : const Color(0xFF64748B),
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() {
                      feedingMode = FeedingScheduleMode.every4Hours;
                      intervalRemaining = Duration(hours: intervalHours);
                      isFeedingEnabled = true;
                    }),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      decoration: BoxDecoration(
                        color: !isFixed
                            ? const Color(0xFF0284C7)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        'Tiap ${intervalHours}j',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: !isFixed
                              ? Colors.white
                              : const Color(0xFF64748B),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            feedingHelperText,
            style: const TextStyle(
              fontSize: 11.5,
              color: Color(0xFF64748B),
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIntensitasCahayaCard() {
    final progress = (lightPercent / 100.0).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFFDE68A)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: const BoxDecoration(
                  color: Color(0xFFFEF3C7),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.lightbulb_outline_rounded,
                  color: Color(0xFFD97706),
                  size: 20,
                ),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Intensitas Cahaya',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F172A),
                    height: 1.2,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: const Color(0xFFE2E8F0),
              valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFF59E0B)),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '${lightPercent.round()}%',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
              Text(
                formattedLux,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                  color: Color(0xFF64748B),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: () => setState(() => isParanetClosing = !isParanetClosing),
            child: Row(
              children: [
                Icon(
                  isParanetClosing
                      ? Icons.arrow_drop_up_rounded
                      : Icons.arrow_drop_down_rounded,
                  size: 18,
                  color: const Color(0xFF334155),
                ),
                Expanded(
                  child: Text(
                    isParanetClosing
                        ? 'Paranet : ON (Menutup)'
                        : 'Paranet : OFF (Terbuka)',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF334155),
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

  Widget _buildAmmoniaCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isAmmoniaSafe ? const Color(0xFFF0FDF4) : const Color(0xFFFFF1F2),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isAmmoniaSafe
              ? const Color(0xFF86EFAC)
              : const Color(0xFFFECDD3),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: isAmmoniaSafe
                      ? const Color(0xFFDCFCE7)
                      : const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.water_drop_outlined,
                  color: isAmmoniaSafe
                      ? const Color(0xFF16A34A)
                      : const Color(0xFFDC2626),
                  size: 26,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Ammonia Level',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF475569),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          ammoniaPpm.toStringAsFixed(2),
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            color: isAmmoniaSafe
                                ? const Color(0xFF15803D)
                                : const Color(0xFFDC2626),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'ppm',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: isAmmoniaSafe
                                ? const Color(0xFF16A34A)
                                : const Color(0xFFDC2626),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: isAmmoniaSafe
                                ? const Color(0xFF15803D)
                                : const Color(0xFFDC2626),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            isAmmoniaSafe ? 'Aman' : 'Bahaya',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List.generate(5, (i) {
                  final active = isAmmoniaSafe ? i == 0 : i >= 3;
                  return Container(
                    width: 6,
                    height: 10.0 + (i * 5.0),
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
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: isAmmoniaSafe
                  ? const Color(0xFFDCFCE7).withValues(alpha: 0.65)
                  : const Color(0xFFFFE4E6),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isAmmoniaSafe
                    ? const Color(0xFF86EFAC)
                    : const Color(0xFFFCA5A5),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  isAmmoniaSafe
                      ? Icons.check_circle_outline
                      : Icons.warning_amber_rounded,
                  size: 20,
                  color: isAmmoniaSafe
                      ? const Color(0xFF15803D)
                      : const Color(0xFFB91C1C),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isAmmoniaSafe
                            ? 'Kadar Ammonia Aman (Notif_OFF)'
                            : 'Kadar Ammonia Tinggi (Notif_ON)',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: isAmmoniaSafe
                              ? const Color(0xFF14532D)
                              : const Color(0xFF991B1B),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Kualitas air ${isAmmoniaSafe ? 'aman di bawah' : 'melewati'} ambang batas ${ammoniaSafeLimit.toStringAsFixed(2)} ppm',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: isAmmoniaSafe
                              ? const Color(0xFF166534)
                              : const Color(0xFF7F1D1D),
                        ),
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

  Widget _buildRingkasanStatusCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              'Ringkasan Status',
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildSummaryColumn(
                  icon: Icons.thermostat_outlined,
                  iconColor: const Color(0xFF0284C7),
                  title: 'Suhu Air',
                  value: '${waterTemp.toStringAsFixed(1)}°C',
                  status: isTempNormal ? 'Normal' : 'Alert',
                  statusColor: isTempNormal
                      ? const Color(0xFF16A34A)
                      : const Color(0xFFDC2626),
                ),
              ),
              _verticalDivider(),
              Expanded(
                child: _buildSummaryColumn(
                  icon: Icons.wb_sunny_outlined,
                  iconColor: const Color(0xFFF59E0B),
                  title: 'Cahaya',
                  value: '${lightPercent.round()}%',
                  status: isParanetClosing ? 'Paranet : ON' : 'Paranet : OFF',
                  statusColor: const Color(0xFF16A34A),
                ),
              ),
              _verticalDivider(),
              Expanded(
                child: _buildSummaryColumn(
                  icon: Icons.access_time_rounded,
                  iconColor: const Color(0xFF0284C7),
                  title: 'Pakan',
                  value: formattedFeedingDisplay,
                  valueMonospace: true,
                  status: isFeedingEnabled ? 'Aktif' : 'Nonaktif',
                  statusColor: isFeedingEnabled
                      ? const Color(0xFF16A34A)
                      : const Color(0xFF64748B),
                ),
              ),
              _verticalDivider(),
              Expanded(
                child: _buildSummaryColumn(
                  icon: Icons.water_drop_outlined,
                  iconColor: const Color(0xFF0284C7),
                  title: 'Amonia',
                  value: '${ammoniaPpm.toStringAsFixed(2)} ppm',
                  status: isAmmoniaSafe ? 'Aman' : 'Bahaya',
                  statusColor: isAmmoniaSafe
                      ? const Color(0xFF16A34A)
                      : const Color(0xFFDC2626),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryColumn({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String value,
    required String status,
    required Color statusColor,
    bool valueMonospace = false,
  }) {
    return Column(
      children: [
        Icon(icon, color: iconColor, size: 20),
        const SizedBox(height: 6),
        Text(
          title,
          style: const TextStyle(
            fontSize: 11,
            color: Color(0xFF64748B),
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: TextStyle(
              fontFamily: valueMonospace ? 'monospace' : null,
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: const Color(0xFF0F172A),
            ),
          ),
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            status,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: statusColor,
            ),
          ),
        ),
      ],
    );
  }

  Widget _verticalDivider() {
    return Container(
      width: 1,
      height: 64,
      color: const Color(0xFFE2E8F0),
    );
  }

  // ==================== TAB 1: HISTORY (SCAN GEODESIK YOLO) ====================
  Widget _buildHistoryScanYoloPage() {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(14),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFFBAE6FD), width: 1.2),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0284C7).withValues(alpha: 0.06),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: const [
                  Expanded(
                    child: Text(
                      'Hasil Terakhir Scan Geodesik YOLO',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ),
                  Text(
                    'Sampel Lab',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF0284C7),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _DashedBorderBox(
                color: const Color(0xFFCBD5E1),
                borderRadius: 18,
                child: Container(
                  width: double.infinity,
                  height: 165,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: hasScanResult
                      ? Stack(
                          fit: StackFit.expand,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(18),
                              child: Container(
                                color: const Color(0xFF0F172A),
                                child: const Center(
                                  child: Icon(
                                    Icons.analytics_outlined,
                                    color: Color(0xFF38BDF8),
                                    size: 56,
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              top: 10,
                              right: 10,
                              child: GestureDetector(
                                onTap: () {
                                  setState(() {
                                    hasScanResult = false;
                                    detectedCount = 0;
                                    avgLengthCm = 0.00;
                                    avgAreaCm2 = 0.00;
                                    dominantGrade = 'Belum tersedia';
                                  });
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black54,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Text(
                                    'Reset',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        )
                      : const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 20),
                          child: Text(
                            'Belum ada foto yang dipindai di Tahap 3.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14,
                              color: Color(0xFF64748B),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _buildMetricBox(
                      label: 'Jumlah',
                      value: '$detectedCount ekor',
                      valueColor: const Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildMetricBox(
                      label: 'Rata Panjang',
                      value: '${avgLengthCm.toStringAsFixed(2)} cm',
                      valueColor: const Color(0xFF0284C7),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildMetricBox(
                      label: 'Rata Luas',
                      value: '${avgAreaCm2.toStringAsFixed(2)} cm²',
                      valueColor: const Color(0xFF15803D),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0F9FF),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFBAE6FD)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Grade Bibit Dominan',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0284C7),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      dominantGrade,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _openGeodesicLabModal,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0284C7),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 0,
                  ),
                  icon: const Icon(Icons.crop_free_rounded, size: 20),
                  label: const Text(
                    'Buka Lab Scan Geodesik (Tahap 3)',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMetricBox({
    required String label,
    required String value,
    required Color valueColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              color: Color(0xFF64748B),
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                color: valueColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==================== TAB 2: NOTIFICATION ====================
  Widget _buildNotificationPage() {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: const Row(
              children: [
                Icon(Icons.notifications_active_outlined,
                    color: Color(0xFF1D6CE6)),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Log Notifikasi Sistem',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Suhu 27.5°C normal • Amonia 1.80 ppm aman.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFF64748B),
                        ),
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

  // ==================== TAB 3: PROFILE ====================
  Widget _buildProfilePage() {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: const Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: Color(0xFFDBEAFE),
                  child: Icon(Icons.person, color: Color(0xFF1D6CE6)),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'LELESmart Controller',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Node Kolam Bibit Lele • ESP32 & YOLO Lab',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFF64748B),
                        ),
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

  // ==================== BOTTOM BAR (HOME | HISTORY | NOTIFICATION | PROFILE) ====================
  Widget _buildBottomBar() {
    const activeColor = Color(0xFF1D6CE6);
    const inactiveColor = Color(0xFF64748B);

    final items = [
      (
        icon: Icons.home_outlined,
        activeIcon: Icons.home_rounded,
        label: 'Home',
        badge: 0,
      ),
      (
        icon: Icons.crop_free_rounded,
        activeIcon: Icons.crop_free_rounded,
        label: 'Scan Lele (YOLO)',
        badge: 0,
      ),
      (
        icon: Icons.notifications_outlined,
        activeIcon: Icons.notifications_rounded,
        label: 'Notification',
        badge: unreadNotifications,
      ),
      (
        icon: Icons.person_outline,
        activeIcon: Icons.person_rounded,
        label: 'Profile',
        badge: 0,
      ),
    ];

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, -3),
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

              Widget iconWidget = Icon(
                isSelected ? item.activeIcon : item.icon,
                size: 24,
                color: color,
              );

              if (item.badge > 0) {
                iconWidget = Badge(
                  backgroundColor: const Color(0xFFDC2626),
                  textColor: Colors.white,
                  label: Text(
                    '${item.badge}',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  child: iconWidget,
                );
              }

              return Expanded(
                child: InkWell(
                  onTap: () => _onTabSelected(index),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(height: 4),
                      iconWidget,
                      const SizedBox(height: 3),
                      Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight:
                              isSelected ? FontWeight.w700 : FontWeight.w500,
                          color: color,
                        ),
                      ),
                      const SizedBox(height: 4),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        height: 3,
                        width: isSelected ? 46 : 0,
                        decoration: BoxDecoration(
                          color: activeColor,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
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
}

class _DashedBorderBox extends StatelessWidget {
  final Widget child;
  final Color color;
  final double borderRadius;

  const _DashedBorderBox({
    required this.child,
    required this.color,
    this.borderRadius = 16,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashedRectPainter(
        color: color,
        borderRadius: borderRadius,
      ),
      child: child,
    );  
  }
}

class _DashedRectPainter extends CustomPainter {
  final Color color;
  final double borderRadius;

  _DashedRectPainter({required this.color, required this.borderRadius});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          Radius.circular(borderRadius),
        ),
      );

    const dashWidth = 6.0;
    const dashSpace = 4.0;
    for (final metric in path.computeMetrics()) {
      double distance = 0.0;
      while (distance < metric.length) {
        final next = distance + dashWidth;
        canvas.drawPath(
          metric.extractPath(distance, next.clamp(0.0, metric.length)),
          paint,
        );
        distance = next + dashSpace;
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}