import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import '../models/kolam_models.dart';
import '../services/railway_service.dart';
import '../widgets/dashed_border_box.dart';

class ScanYoloTab extends StatefulWidget {
  final RailwayService railway;

  const ScanYoloTab({super.key, required this.railway});

  @override
  State<ScanYoloTab> createState() => _ScanYoloTabState();
}

class _ScanYoloTabState extends State<ScanYoloTab> {
  bool _isScanning = false;
  String _progressText = 'Menyiapkan kamera & model YOLO...';
  YoloScanResult _result = const YoloScanResult();

  @override
  void initState() {
    super.initState();
    _loadLastResult();
  }

  Future<void> _loadLastResult() async {
    try {
      final latest = await widget.railway.fetchLatestYolo();
      if (latest != null && latest.status == 'DONE' && mounted) {
        setState(() => _result = latest);
      }
    } catch (_) {}
  }

  Future<void> _pollJobUntilDone(int targetJobId) async {
    for (int i = 0; i < 20; i++) {
      await Future.delayed(const Duration(seconds: 2));
      if (!mounted) return;

      final latest = await widget.railway.fetchLatestYolo();
      if (latest != null && latest.jobId == targetJobId) {
        if (latest.status == 'DONE') {
          setState(() {
            _result = latest;
            _isScanning = false;
          });
          return;
        } else if (latest.status == 'ERROR') {
          throw Exception(latest.grade);
        }
      }
    }
    throw Exception('Timeout menunggu hasil dari Worker Colab.');
  }

  Future<void> _scanViaCamera() async {
    if (_isScanning) return;
    setState(() {
      _isScanning = true;
      _progressText = 'Memicu ESP32-CAM & mengukur panjang geodesik...';
    });

    try {
      final jobId = await widget.railway.startYoloFromCamera();
      await _pollJobUntilDone(jobId);
    } catch (e) {
      if (mounted) {
        setState(() => _isScanning = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Scan gagal: $e')),
        );
      }
    }
  }

  Future<void> _scanViaDriveOrGallery() async {
    if (_isScanning) return;

    // Membuka Android System File Picker (muncul menu Google Drive & Galeri)
    final files = await FilePicker.pickFiles(
      type: FileType.image,
    );

    if (files.isEmpty) return;

    setState(() {
      _isScanning = true;
      _progressText = 'Mengunggah foto & menjalankan YOLO Geodesik...';
    });

    try {
      final file = files.first;
      if (file.path == null) {
        throw Exception('Path gambar tidak ditemukan dari penyimpanan.');
      }

      final bytes = await File(file.path!).readAsBytes();
      final jobId = await widget.railway.startYoloFromGallery(bytes);
      await _pollJobUntilDone(jobId);
    } catch (e) {
      if (mounted) {
        setState(() => _isScanning = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Upload foto gagal: $e')),
        );
      }
    }
  }

  void _openFullScreenPreview() {
    if (_result.imageBytes == null) return;
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(12),
        child: InteractiveViewer(
          minScale: 0.8,
          maxScale: 4.0,
          child: Image.memory(_result.imageBytes!, fit: BoxFit.contain),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasImage = _result.status == 'DONE' && _result.imageBytes != null;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(14),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFFBAE6FD), width: 1.2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'Hasil Scan Geodesik YOLO',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ),
                  Text(
                    _result.updatedAt,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF0284C7),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              DashedBorderBox(
                color: const Color(0xFFCBD5E1),
                borderRadius: 18,
                child: Container(
                  width: double.infinity,
                  height: 220,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: _isScanning
                      ? Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const CircularProgressIndicator(
                                color: Color(0xFF0284C7)),
                            const SizedBox(height: 12),
                            Text(
                              _progressText,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF0284C7),
                              ),
                            ),
                          ],
                        )
                      : hasImage
                          ? GestureDetector(
                              onTap: _openFullScreenPreview,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(18),
                                child: Image.memory(
                                  _result.imageBytes!,
                                  width: double.infinity,
                                  height: 220,
                                  fit: BoxFit.cover,
                                ),
                              ),
                            )
                          : const Text(
                              'Belum ada foto yang dipindai.\nPilih Drive/Galeri atau Kamera ESP32 di bawah.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                color: Color(0xFF64748B),
                              ),
                            ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _metricBox('Jumlah', '${_result.count} ekor'),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _metricBox('Rata Panjang',
                        '${_result.avgLengthCm.toStringAsFixed(2)} cm'),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _metricBox('Rata Luas',
                        '${_result.avgAreaCm2.toStringAsFixed(2)} cm²'),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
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
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0284C7),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _result.grade,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isScanning ? null : _scanViaDriveOrGallery,
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.folder_open_rounded),
                      label: const Text('Drive / Galeri'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _isScanning ? null : _scanViaCamera,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0284C7),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.camera_alt_outlined),
                      label: const Text('Kamera ESP32'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _metricBox(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          Text(label,
              style:
                  const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
              ),
            ),
          ),
        ],
      ),
    );
  }
}