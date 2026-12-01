import 'dart:typed_data';

enum FeedingScheduleMode { fixedTime, every4Hours }

class KolamStatus {
  final double suhu;
  final double cahayaLux;
  final double amoniaPpm;
  final bool isHeaterOn;
  final bool isParanetClosing;
  final String ringkasan;
  final String updatedAt;

  const KolamStatus({
    this.suhu = 27.5,
    this.cahayaLux = 78000.0,
    this.amoniaPpm = 1.80,
    this.isHeaterOn = false,
    this.isParanetClosing = true,
    this.ringkasan = 'Menunggu sinkronisasi sensor...',
    this.updatedAt = 'Menunggu sensor...',
  });

  factory KolamStatus.fromJson(Map<String, dynamic> json) {
    return KolamStatus(
      suhu: (json['suhu'] ?? 27.5).toDouble(),
      cahayaLux: (json['cahaya_lux'] ?? 78000.0).toDouble(),
      amoniaPpm: (json['amonia_ppm'] ?? 1.80).toDouble(),
      isHeaterOn: (json['heater'] ?? 'OFF').toString().toUpperCase() == 'ON',
      isParanetClosing:
          (json['paranet'] ?? 'TUTUP').toString().toUpperCase() == 'TUTUP',
      ringkasan: (json['ringkasan'] ??
              json['decision_c45'] ??
              'Menunggu data sensor...')
          .toString(),
      updatedAt: (json['updated_at'] ?? 'Baru saja').toString(),
    );
  }
}

class YoloScanResult {
  final int jobId;
  final String status;
  final Uint8List? imageBytes;
  final int count;
  final double avgLengthCm;
  final double avgAreaCm2;
  final String grade;
  final String updatedAt;

  const YoloScanResult({
    this.jobId = 0,
    this.status = 'IDLE',
    this.imageBytes,
    this.count = 0,
    this.avgLengthCm = 0.0,
    this.avgAreaCm2 = 0.0,
    this.grade = 'Belum tersedia',
    this.updatedAt = 'Sampel Lab',
  });
}