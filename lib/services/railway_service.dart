import 'dart:async';
import 'dart:convert';
import 'dart:core';
import 'dart:io';
import 'dart:typed_data';
import '../models/kolam_models.dart';

class RailwayService {
  static const String baseUrl =
      'https://lelesmartbackend-production.up.railway.app';

  final HttpClient _client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 6)
    ..idleTimeout = const Duration(seconds: 15);

  void dispose() {
    _client.close(force: true);
  }

  Future<KolamStatus> fetchStatusKolam() async {
    final req = await _client.getUrl(Uri.parse('$baseUrl/status-kolam'));
    final res = await req.close().timeout(const Duration(seconds: 6));
    if (res.statusCode != 200) {
      throw Exception('HTTP ${res.statusCode}');
    }
    final body = await res.transform(utf8.decoder).join();
    return KolamStatus.fromJson(jsonDecode(body) as Map<String, dynamic>);
  }

  Future<String> kirimPerintahS3(String cmd) async {
    final req = await _client.postUrl(Uri.parse('$baseUrl/s3-command'));
    req.headers.set(HttpHeaders.contentTypeHeader, 'text/plain; charset=utf-8');
    final payload = utf8.encode(cmd);
    req.contentLength = payload.length;
    req.add(payload);
    await req.flush();

    final res = await req.close().timeout(const Duration(seconds: 6));
    final body = await res.transform(utf8.decoder).join();
    if (res.statusCode != 200) {
      throw Exception('HTTP ${res.statusCode}');
    }
    return body.trim();
  }

  Future<void> syncPakanConfig({
    required bool enabled,
    required FeedingScheduleMode mode,
    required int fixedHour,
    required int fixedMinute,
    required int intervalHours,
  }) async {
    final req = await _client.postUrl(Uri.parse('$baseUrl/pakan-config'));
    req.headers.set(
      HttpHeaders.contentTypeHeader,
      'application/json; charset=utf-8',
    );
    final payload = utf8.encode(jsonEncode({
      'enabled': enabled,
      'mode': mode == FeedingScheduleMode.fixedTime ? 'FIXED' : 'INTERVAL',
      'fixed_hour': fixedHour,
      'fixed_minute': fixedMinute,
      'interval_hours': intervalHours,
    }));
    req.contentLength = payload.length;
    req.add(payload);
    await req.flush();

    final res = await req.close().timeout(const Duration(seconds: 6));
    await res.drain<void>();
    return null;
  }

  Future<int> startYoloFromCamera() async {
    final trigReq = await _client.postUrl(Uri.parse('$baseUrl/trigger'));
    trigReq.contentLength = 0;
    await trigReq.flush();
    final trigRes = await trigReq.close().timeout(const Duration(seconds: 6));
    await trigRes.drain<void>();
    if (trigRes.statusCode != 200) {
      throw Exception('Gagal trigger ESP32-CAM (HTTP ${trigRes.statusCode})');
    }

    final jobReq = await _client.postUrl(Uri.parse('$baseUrl/yolo-start'));
    jobReq.contentLength = 0;
    await jobReq.flush();
    final jobRes = await jobReq.close().timeout(const Duration(seconds: 6));
    final body = await jobRes.transform(utf8.decoder).join();
    if (jobRes.statusCode != 200) {
      throw Exception('Gagal memulai antrean YOLO (HTTP ${jobRes.statusCode})');
    }
    final data = jsonDecode(body) as Map<String, dynamic>;
    return (data['job_id'] ?? 0) as int;
  }

  Future<int> startYoloFromGallery(Uint8List imageBytes) async {
    final req = await _client.postUrl(Uri.parse('$baseUrl/yolo-upload'));
    req.headers.set(
      HttpHeaders.contentTypeHeader,
      'application/json; charset=utf-8',
    );
    final payload = utf8.encode(jsonEncode({
      'image_base64': base64Encode(imageBytes),
    }));
    req.contentLength = payload.length;
    req.add(payload);
    await req.flush();

    final res = await req.close().timeout(const Duration(seconds: 12));
    final body = await res.transform(utf8.decoder).join();
    if (res.statusCode != 200) {
      throw Exception('Gagal unggah foto galeri (HTTP ${res.statusCode})');
    }
    final data = jsonDecode(body) as Map<String, dynamic>;
    return (data['job_id'] ?? 0) as int;
  }

  Future<YoloScanResult?> fetchLatestYolo() async {
    final req = await _client.getUrl(Uri.parse('$baseUrl/yolo-latest'));
    final res = await req.close().timeout(const Duration(seconds: 6));
    if (res.statusCode != 200) return null;

    final body = await res.transform(utf8.decoder).join();
    final data = jsonDecode(body) as Map<String, dynamic>;
    final String b64 = (data['image_base64'] ?? '').toString();
    Uint8List? bytes;
    if (b64.isNotEmpty) {
      try {
        bytes = base64Decode(b64);
      } catch (_) {}
    }

    return YoloScanResult(
      jobId: (data['job_id'] ?? 0) as int,
      status: (data['status'] ?? 'IDLE').toString(),
      imageBytes: bytes,
      count: (data['count'] ?? 0) as int,
      avgLengthCm: (data['avg_length_cm'] ?? 0.0).toDouble(),
      avgAreaCm2: (data['avg_area_cm2'] ?? 0.0).toDouble(),
      grade: (data['grade'] ?? 'Belum tersedia').toString(),
      updatedAt: (data['updated_at'] ?? 'Baru saja').toString(),
    );
  }

  Future<List<Map<String, dynamic>>> fetchHistoryKolam({int limit = 24}) async {
    final req = await _client.getUrl(
      Uri.parse('$baseUrl/history-kolam?limit=$limit'),
    );
    final res = await req.close().timeout(const Duration(seconds: 6));
    if (res.statusCode != 200) return [];

    final body = await res.transform(utf8.decoder).join();
    final data = jsonDecode(body) as Map<String, dynamic>;
    final List<dynamic> rawItems = (data['items'] ?? []) as List<dynamic>;
    return rawItems.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }
}