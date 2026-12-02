import 'package:material_ui/material_ui.dart';
import '../models/kolam_models.dart';
import '../services/railway_service.dart';

class NotificationTab extends StatefulWidget {
  final KolamStatus status;
  final RailwayService railway;

  const NotificationTab({
    super.key,
    required this.status,
    required this.railway,
  });

  @override
  State<NotificationTab> createState() => _NotificationTabState();
}

class _NotificationTabState extends State<NotificationTab> {
  List<Map<String, dynamic>> _historyList = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadFirebaseHistory();
  }

  Future<void> _loadFirebaseHistory() async {
    setState(() => _loading = true);
    try {
      final items = await widget.railway.fetchHistoryKolam(limit: 24);
      if (mounted) {
        setState(() {
          _historyList = items;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  double get _avgSuhu {
    if (_historyList.isEmpty) return widget.status.suhu;
    final total = _historyList.fold<double>(
      0.0,
      (sum, item) => sum + ((item['suhu'] ?? 0) as num).toDouble(),
    );
    return total / _historyList.length;
  }

  double get _avgAmonia {
    if (_historyList.isEmpty) return widget.status.amoniaPpm;
    final total = _historyList.fold<double>(
      0.0,
      (sum, item) => sum + ((item['amonia_ppm'] ?? 0) as num).toDouble(),
    );
    return total / _historyList.length;
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _loadFirebaseHistory,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
          children: [
            // 1. Ringkasan Rata-Rata Log Firebase
            if (_historyList.isNotEmpty) ...[
              Row(
                children: [
                  Expanded(
                    child: _summaryChip(
                      label: 'Rata Suhu (${_historyList.length} Log)',
                      value: '${_avgSuhu.toStringAsFixed(1)}°C',
                      color: const Color(0xFF0284C7),
                      bgColor: const Color(0xFFF0F9FF),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _summaryChip(
                      label: 'Rata Amonia',
                      value: '${_avgAmonia.toStringAsFixed(2)} ppm',
                      color: const Color(0xFF16A34A),
                      bgColor: const Color(0xFFF0FDF4),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _buildMiniSuhuChart(),
              const SizedBox(height: 14),
            ],

            // 2. Header Daftar Riwayat Per Jam
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Riwayat Kolam Per Jam (Firebase)',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
                IconButton(
                  onPressed: _loadFirebaseHistory,
                  tooltip: 'Muat ulang dari Firebase',
                  icon: const Icon(Icons.refresh_rounded, size: 20),
                ),
              ],
            ),

            // 3. Daftar Kartu Riwayat Tiap Jam
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(28),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_historyList.isEmpty)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: const Text(
                  'Belum ada riwayat per jam tersimpan di Firebase.\n'
                  'Backend Railway otomatis menyimpan 1 log setiap pergantian jam saat ESP32-S3 aktif.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                ),
              )
            else
              ..._historyList.map((item) {
                final double suhu = ((item['suhu'] ?? 0) as num).toDouble();
                final double amonia =
                    ((item['amonia_ppm'] ?? 0) as num).toDouble();
                final double lux =
                    ((item['cahaya_lux'] ?? 0) as num).toDouble();
                final bool amoniaOk = amonia < 5.0;

                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.schedule_rounded,
                                  size: 16, color: Color(0xFF0284C7)),
                              const SizedBox(width: 6),
                              Text(
                                '${item['tanggal'] ?? '-'} • ${item['jam'] ?? '-'}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: amoniaOk
                                  ? const Color(0xFFF0FDF4)
                                  : const Color(0xFFFFF1F2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              amoniaOk ? 'Aman' : 'Waspada',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: amoniaOk
                                    ? const Color(0xFF16A34A)
                                    : const Color(0xFFDC2626),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _miniMetric(
                                'Suhu', '${suhu.toStringAsFixed(1)}°C'),
                          ),
                          Expanded(
                            child: _miniMetric(
                                'Amonia', '${amonia.toStringAsFixed(2)} ppm'),
                          ),
                          Expanded(
                            child: _miniMetric('Cahaya',
                                '${(lux / 1000).toStringAsFixed(1)}k Lux'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Heater: ${item['heater'] ?? '-'}  •  Paranet: ${item['paranet'] ?? '-'}',
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF475569),
                        ),
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _summaryChip({
    required String label,
    required String value,
    required Color color,
    required Color bgColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Color(0xFF475569),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniSuhuChart() {
    // Ambil maksimal 8 jam terakhir dan urutkan dari jam terlama ke terbaru
    final recent = _historyList.take(8).toList().reversed.toList();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Tren Suhu Air Per Jam (°C)',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 92,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: recent.map((item) {
                final double suhu = ((item['suhu'] ?? 27.0) as num).toDouble();
                final double ratio = ((suhu - 22.0) / 12.0).clamp(0.18, 1.0);
                final String jam = (item['jam'] ?? '').toString();

                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          suhu.toStringAsFixed(1),
                          style: const TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0369A1),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          height: 54 * ratio,
                          decoration: BoxDecoration(
                            color: suhu < 27.0
                                ? const Color(0xFF38BDF8)
                                : const Color(0xFF0284C7),
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          jam.length >= 2 ? jam.substring(0, 2) : jam,
                          style: const TextStyle(
                            fontSize: 10,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniMetric(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            fontFamily: 'monospace',
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: Color(0xFF0F172A),
          ),
        ),
      ],
    );
  }
}