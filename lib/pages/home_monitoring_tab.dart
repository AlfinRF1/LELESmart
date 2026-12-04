import 'dart:async';
import 'package:flutter/material.dart';
import '../models/kolam_models.dart';
import '../services/railway_service.dart';

class HomeMonitoringTab extends StatefulWidget {
  final KolamStatus status;
  final bool isOnline;
  final RailwayService railway;
  final Future<void> Function() onRefresh;

  const HomeMonitoringTab({
    super.key,
    required this.status,
    required this.isOnline,
    required this.railway,
    required this.onRefresh,
  });

  @override
  State<HomeMonitoringTab> createState() => _HomeMonitoringTabState();
}

class _HomeMonitoringTabState extends State<HomeMonitoringTab> {
  bool _isSendingCmd = false;

  // Kontrol Jam Pakan Otomatis
  bool isFeedingEnabled = true;
  FeedingScheduleMode feedingMode = FeedingScheduleMode.fixedTime;
  TimeOfDay fixedFeedingTime = const TimeOfDay(hour: 8, minute: 0);
  int intervalHours = 4;
  Duration intervalRemaining = const Duration(hours: 4);
  Timer? _feedingTicker;

  // Kontrol Paranet Auto/Manual
  bool isParanetAutoEnabled = true;
  bool? _manualParanetOverride;

  // Kontrol Heater Auto/Manual
  bool isHeaterAutoEnabled = true;
  bool? _manualHeaterOverride;

  bool get isTempNormal =>
      widget.status.suhu >= 27.0 && widget.status.suhu <= 30.0;

  bool get isAmmoniaSafe => widget.status.amoniaPpm < 5.0;

  double get lightPercent =>
      ((widget.status.cahayaLux / 100000.0) * 100.0).clamp(0.0, 100.0);

  bool get effectiveParanetClosing =>
      _manualParanetOverride ?? widget.status.isParanetClosing;

  bool get effectiveHeaterOn =>
      _manualHeaterOverride ?? widget.status.isHeaterOn;

  String get formattedLux {
    final lux = widget.status.cahayaLux.round();
    if (lux >= 1000) return '${(lux / 1000).round()}k Lux';
    return '$lux Lux';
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

  @override
  void initState() {
    super.initState();
    _syncPakanConfig();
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

  @override
  void dispose() {
    _feedingTicker?.cancel();
    super.dispose();
  }

  void _syncPakanConfig() {
    widget.railway.syncPakanConfig(
      enabled: isFeedingEnabled,
      mode: feedingMode,
      fixedHour: fixedFeedingTime.hour,
      fixedMinute: fixedFeedingTime.minute,
      intervalHours: intervalHours,
    );
  }

  Future<void> _kirimPerintah(String cmd) async {
    if (_isSendingCmd) return;
    setState(() => _isSendingCmd = true);
    try {
      final resp = await widget.railway.kirimPerintahS3(cmd);
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text('Perintah $cmd terkirim ($resp)'),
              duration: const Duration(milliseconds: 1200),
            ),
          );
      }
      await widget.onRefresh();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal kirim $cmd: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSendingCmd = false);
    }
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
      _syncPakanConfig();
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 24),
        child: Column(
          children: [
            _buildSuhuAirHeroCard(),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Column(
                children: [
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
          ],
        ),
      ),
    );
  }

  Widget _buildSuhuAirHeroCard() {
    final topPadding = MediaQuery.of(context).padding.top;
    final canManualHeater = !isHeaterAutoEnabled && !_isSendingCmd;

    return SizedBox(
      height: 342 + topPadding,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // 1. Background Banner Kolam & Lele
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 225 + topPadding,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  'assets/images/lele_bg.png',
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFF0284C7), Color(0xFF0369A1)],
                      ),
                    ),
                  ),
                ),
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0.0, 0.72, 1.0],
                      colors: [
                        Colors.black.withValues(alpha: 0.15),
                        Colors.transparent,
                        const Color(0xFFF1F5F9).withValues(alpha: 0.85),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(18, topPadding + 14, 18, 0),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Image.asset(
                            'assets/images/LeleSmart.png',
                            height: 62,
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) => const Text(
                              'Lele Smart',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 32,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Padding(
                            padding: EdgeInsets.only(left: 6),
                            child: Text(
                              'Monitoring Kolam',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                shadows: [
                                  Shadow(
                                    color: Color(0x55000000),
                                    blurRadius: 6,
                                    offset: Offset(0, 1),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: widget.isOnline
                                    ? const Color(0xFF4ADE80)
                                    : const Color(0xFFF87171),
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              widget.isOnline ? 'ONLINE' : 'OFFLINE',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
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
          ),

          // 2. Kartu Suhu Air + Kontrol Manual Heater
          Positioned(
            left: 14,
            right: 14,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              decoration: BoxDecoration(
                color: const Color(0xFFF4F8FE),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.white, width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0F172A).withValues(alpha: 0.08),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IntrinsicHeight(
                    child: Row(
                      children: [
                        Container(
                          width: 58,
                          height: 58,
                          decoration: const BoxDecoration(
                            color: Color(0xFFD6E6FA),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.thermostat_rounded,
                            color: Color(0xFF0A4DA2),
                            size: 32,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 5,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Text(
                                'Suhu Air',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF475569),
                                ),
                              ),
                              const SizedBox(height: 2),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  '${widget.status.suhu.toStringAsFixed(1)}° C',
                                  style: const TextStyle(
                                    fontSize: 25,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFF334155),
                                    height: 1.1,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 5),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 3),
                                decoration: BoxDecoration(
                                  color: isTempNormal
                                      ? const Color(0xFFBBF7D0)
                                      : const Color(0xFFFECDD3),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      isTempNormal
                                          ? Icons.check_circle_rounded
                                          : Icons.warning_rounded,
                                      size: 13,
                                      color: isTempNormal
                                          ? const Color(0xFF16A34A)
                                          : const Color(0xFFDC2626),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      isTempNormal ? 'Normal' : 'Di Luar Batas',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: isTempNormal
                                            ? const Color(0xFF15803D)
                                            : const Color(0xFFDC2626),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          width: 1.5,
                          margin: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          color: const Color(0xFF93C5FD),
                        ),
                        Expanded(
                          flex: 4,
                          child: Row(
                            children: [
                              const Icon(
                                Icons.thermostat_outlined,
                                color: Color(0xFF0A4DA2),
                                size: 22,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Text(
                                      'Rentang Ideal',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF475569),
                                      ),
                                    ),
                                    const Text(
                                      '27 – 30°C',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF334155),
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: effectiveHeaterOn
                                            ? const Color(0xFFEA580C)
                                            : const Color(0xFF64748B),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        'Heater : ${effectiveHeaterOn ? 'ON' : 'OFF'}',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                        ),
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
                  ),
                  const SizedBox(height: 10),
                  // Bar Kontrol Heater Auto / Manual ON / OFF
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFDBEAFE)),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.local_fire_department_rounded,
                          size: 16,
                          color: effectiveHeaterOn
                              ? const Color(0xFFEA580C)
                              : const Color(0xFF94A3B8),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          isHeaterAutoEnabled ? 'Auto C4.5' : 'Manual',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF334155),
                          ),
                        ),
                        Transform.scale(
                          scale: 0.78,
                          child: Switch(
                            value: isHeaterAutoEnabled,
                            activeTrackColor: const Color(0xFFEA580C),
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            onChanged: (val) {
                              setState(() {
                                isHeaterAutoEnabled = val;
                                if (val) _manualHeaterOverride = null;
                              });
                              if (val) _kirimPerintah('HEATER_AUTO');
                            },
                          ),
                        ),
                        const Spacer(),
                        SizedBox(
                          height: 28,
                          child: ElevatedButton(
                            onPressed: canManualHeater
                                ? () {
                                    setState(
                                        () => _manualHeaterOverride = true);
                                    _kirimPerintah('HEATER_ON');
                                  }
                                : null,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFEA580C),
                              foregroundColor: Colors.white,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 10),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              elevation: 0,
                            ),
                            child: const Text(
                              'ON',
                              style: TextStyle(
                                  fontSize: 10.5, fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        SizedBox(
                          height: 28,
                          child: OutlinedButton(
                            onPressed: canManualHeater
                                ? () {
                                    setState(
                                        () => _manualHeaterOverride = false);
                                    _kirimPerintah('HEATER_OFF');
                                  }
                                : null,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF475569),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 10),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child: const Text(
                              'OFF',
                              style: TextStyle(
                                  fontSize: 10.5, fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildJamPakanCard() {
    final isFixed = feedingMode == FeedingScheduleMode.fixedTime;
    final canManualFeed = !isFeedingEnabled && !_isSendingCmd;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F9FF),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFBAE6FD)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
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
                  activeTrackColor: const Color(0xFF0284C7),
                  onChanged: (val) {
                    setState(() => isFeedingEnabled = val);
                    _syncPakanConfig();
                  },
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
                  const Icon(Icons.edit_calendar_rounded,
                      size: 16, color: Color(0xFF0284C7)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    setState(() {
                      feedingMode = FeedingScheduleMode.fixedTime;
                      isFeedingEnabled = true;
                    });
                    _syncPakanConfig();
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    decoration: BoxDecoration(
                      color:
                          isFixed ? const Color(0xFF0284C7) : Colors.white,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      'Jam Tetap',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color:
                            isFixed ? Colors.white : const Color(0xFF64748B),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    setState(() {
                      feedingMode = FeedingScheduleMode.every4Hours;
                      intervalRemaining = Duration(hours: intervalHours);
                      isFeedingEnabled = true;
                    });
                    _syncPakanConfig();
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    decoration: BoxDecoration(
                      color:
                          !isFixed ? const Color(0xFF0284C7) : Colors.white,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      'Tiap ${intervalHours}j',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color:
                            !isFixed ? Colors.white : const Color(0xFF64748B),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed:
                  canManualFeed ? () => _kirimPerintah('PAKAN_MANUAL') : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0284C7),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 9),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11),
                ),
                elevation: 0,
              ),
              icon: const Icon(Icons.set_meal_rounded, size: 15),
              label: Text(
                !isFeedingEnabled ? 'Beri Pakan' : 'Matikan Auto Dulu',
                style: const TextStyle(
                    fontSize: 11, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIntensitasCahayaCard() {
    final canManualParanet = !isParanetAutoEnabled && !_isSendingCmd;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Cahaya &\nParanet',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F172A),
                    height: 1.2,
                  ),
                ),
              ),
              Transform.scale(
                scale: 0.88,
                child: Switch(
                  value: isParanetAutoEnabled,
                  activeTrackColor: const Color(0xFFD97706),
                  onChanged: (val) {
                    setState(() {
                      isParanetAutoEnabled = val;
                      if (val) _manualParanetOverride = null;
                    });
                    if (val) _kirimPerintah('AUTO');
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: (lightPercent / 100.0).clamp(0.0, 1.0),
              minHeight: 7,
              backgroundColor: const Color(0xFFE2E8F0),
              valueColor:
                  const AlwaysStoppedAnimation<Color>(Color(0xFFF59E0B)),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: canManualParanet
                      ? () {
                          setState(() => _manualParanetOverride = false);
                          _kirimPerintah('BUKA');
                        }
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0284C7),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                    elevation: 0,
                  ),
                  child: const Text('Buka',
                      style:
                          TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: ElevatedButton(
                  onPressed: canManualParanet
                      ? () {
                          setState(() => _manualParanetOverride = true);
                          _kirimPerintah('TUTUP');
                        }
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFD97706),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                    elevation: 0,
                  ),
                  child: const Text('Tutup',
                      style:
                          TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: OutlinedButton(
                  onPressed:
                      canManualParanet ? () => _kirimPerintah('STOP') : null,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFDC2626),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text('Stop',
                      style:
                          TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700)),
                ),
              ),
            ],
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
        color:
            isAmmoniaSafe ? const Color(0xFFF0FDF4) : const Color(0xFFFFF1F2),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isAmmoniaSafe
              ? const Color(0xFF86EFAC)
              : const Color(0xFFFECDD3),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.water_drop_outlined,
            color: isAmmoniaSafe
                ? const Color(0xFF16A34A)
                : const Color(0xFFDC2626),
            size: 32,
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
                      color: Color(0xFF475569)),
                ),
                Text(
                  '${widget.status.amoniaPpm.toStringAsFixed(2)} ppm (${isAmmoniaSafe ? 'Aman' : 'Bahaya'})',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: isAmmoniaSafe
                        ? const Color(0xFF15803D)
                        : const Color(0xFFDC2626),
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
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(
                    Icons.bar_chart_rounded,
                    color: Color(0xFF0A4DA2),
                    size: 22,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Ringkasan Status',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF334155),
                    ),
                  ),
                ],
              ),
              Text(
                widget.status.updatedAt,
                style: const TextStyle(fontSize: 10, color: Color(0xFF94A3B8)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _buildSummaryColumn(
                    icon: Icons.thermostat_rounded,
                    iconColor: const Color(0xFF0284C7),
                    title: 'Suhu Air',
                    value: '${widget.status.suhu.toStringAsFixed(1)}° C',
                    statusText: isTempNormal ? 'Normal' : 'Tinggi',
                    isGood: isTempNormal,
                  ),
                ),
                _verticalDivider(),
                Expanded(
                  child: _buildSummaryColumn(
                    icon: Icons.wb_sunny_rounded,
                    iconColor: const Color(0xFFF59E0B),
                    title: 'Cahaya',
                    value: '${lightPercent.round()}%',
                    statusText: effectiveParanetClosing
                        ? 'Paranet : ON'
                        : 'Paranet : OFF',
                    isGood: true,
                  ),
                ),
                _verticalDivider(),
                Expanded(
                  child: _buildSummaryColumn(
                    icon: Icons.set_meal_rounded,
                    iconColor: const Color(0xFF0284C7),
                    title: 'Pakan',
                    value: formattedFeedingDisplay,
                    statusText: isFeedingEnabled ? 'Aktif' : 'Nonaktif',
                    isGood: isFeedingEnabled,
                  ),
                ),
                _verticalDivider(),
                Expanded(
                  child: _buildSummaryColumn(
                    icon: Icons.science_rounded,
                    iconColor: const Color(0xFF0284C7),
                    title: 'Amonia',
                    value: '${widget.status.amoniaPpm.toStringAsFixed(2)} ppm',
                    statusText: isAmmoniaSafe ? 'Normal' : 'Tinggi',
                    isGood: isAmmoniaSafe,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _verticalDivider() {
    return Container(
      width: 1.5,
      margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
      color: const Color(0xFF93C5FD),
    );
  }

  Widget _buildSummaryColumn({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String value,
    required String statusText,
    required bool isGood,
  }) {
    final Color statusColor =
        isGood ? const Color(0xFF16A34A) : const Color(0xFFDC2626);

    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Icon(icon, color: iconColor, size: 28),
        const SizedBox(height: 8),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: Color(0xFF475569),
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: Color(0xFF1E293B),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isGood ? Icons.check_circle_rounded : Icons.error_rounded,
              color: statusColor,
              size: 13,
            ),
            const SizedBox(width: 3),
            Flexible(
              child: Text(
                statusText,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: statusColor,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}