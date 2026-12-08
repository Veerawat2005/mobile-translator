import 'package:camera/camera.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../widgets/live_pulse_dot.dart';
import '../services/sign_classifier.dart';
import '../services/landmark_stream.dart';

/// หน้าที่ 3: Translate Screen (หัวใจหลักของแอป)
/// ดึงเฟรมจากกล้องต่อเนื่อง -> MediaPipe (Kotlin) -> เก็บ 30 เฟรม -> SignClassifier
class TranslateScreen extends StatefulWidget {
  const TranslateScreen({super.key});

  @override
  State<TranslateScreen> createState() => _TranslateScreenState();
}

class _TranslateScreenState extends State<TranslateScreen>
    with WidgetsBindingObserver {
  bool _isTranslating = true;
  bool _speakAloud = true;
  bool _isFrontCamera = true;

  CameraController? _controller;
  CameraDescription? _cameraDescription;
  bool _cameraLoading = true;
  String? _cameraError;

  SignClassifier? _classifier;
  bool _classifierLoading = true;

  final List<List<double>> _frameBuffer = [];
  final List<int> _recentPreds = [];
  bool _busyFrame = false;
  DateTime _lastProcessed = DateTime.fromMillisecondsSinceEpoch(0);

  final List<String> _sentenceWords = [];
  final FlutterTts _tts = FlutterTts();
  double _currentConfidence = 0.0;
  String? _liveGuess;
  double _liveConfidence = 0.0;
  int _framesSeen = 0;

  static const double _threshold = 0.75;
  static const int _stableCount = 8;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initTts();
    _loadClassifier();
    _initCamera();
  }

  Future<void> _initTts() async {
    try {
      final langs = await _tts.getLanguages;
      debugPrint('[TTS] languages has th-TH: ${(langs as List).contains('th-TH')}');
      await _tts.setLanguage('th-TH');
      await _tts.setSpeechRate(0.5);
      await _tts.setVolume(1.0);
    } catch (e) {
      debugPrint('[TTS] init error: $e');
    }
  }

  Future<void> _speak(String word) async {
    if (!_speakAloud) return;
    try {
      await _tts.stop();
      final r = await _tts.speak(word);
      debugPrint('[TTS] speak "$word" -> $r');
    } catch (e) {
      debugPrint('[TTS] speak error: $e');
    }
  }

  Future<void> _loadClassifier() async {
    try {
      final c = await SignClassifier.load();
      if (!mounted) return;
      setState(() {
        _classifier = c;
        _classifierLoading = false;
      });
    } catch (e) {
      debugPrint('[TranslateScreen] classifier load failed: $e');
      if (mounted) setState(() => _classifierLoading = false);
    }
  }

  Future<void> _disposeController({bool notify = true}) async {
    final c = _controller;
    if (c == null) return;
    // ถอด controller ออกจาก widget tree ก่อน แล้วค่อย dispose
    // กัน CameraPreview วาดด้วย controller ที่ dispose ไปแล้ว
    if (notify && mounted) {
      setState(() => _controller = null);
    } else {
      _controller = null;
    }
    try {
      if (c.value.isStreamingImages) await c.stopImageStream();
    } catch (_) {}
    await c.dispose();
  }

  Future<void> _initCamera() async {
    setState(() {
      _cameraLoading = true;
      _cameraError = null;
    });
    await _disposeController();

    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        throw CameraException('NoCamera', 'ไม่พบกล้องในอุปกรณ์นี้');
      }
      final wanted = _isFrontCamera
          ? CameraLensDirection.front
          : CameraLensDirection.back;
      final description = cameras.firstWhere(
            (c) => c.lensDirection == wanted,
        orElse: () => cameras.first,
      );
      _cameraDescription = description;

      final controller = CameraController(
        description,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.yuv420,
      );
      await controller.initialize();

      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _cameraLoading = false;
      });

      if (_isTranslating) await _startStream();
    } on CameraException catch (e) {
      if (!mounted) return;
      setState(() {
        _cameraLoading = false;
        _cameraError = e.code.startsWith('CameraAccess')
            ? 'ไม่ได้รับอนุญาตให้ใช้กล้อง\nกรุณาอนุญาตในการตั้งค่าของอุปกรณ์'
            : (e.description ?? 'เปิดกล้องไม่สำเร็จ (${e.code})');
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _cameraLoading = false;
        _cameraError = 'เปิดกล้องไม่สำเร็จ: $e';
      });
    }
  }

  Future<void> _startStream() async {
    final c = _controller;
    if (c == null || !c.value.isInitialized || c.value.isStreamingImages) return;
    await c.startImageStream(_onCameraImage);
  }

  Future<void> _stopStream() async {
    final c = _controller;
    if (c != null && c.value.isStreamingImages) {
      await c.stopImageStream();
    }
  }

  void _onCameraImage(CameraImage image) {
    if (_busyFrame || !_isTranslating || _classifier == null) return;
    final now = DateTime.now();
    if (now.difference(_lastProcessed).inMilliseconds < 33) return; // ~30 เฟรม/วินาที
    _lastProcessed = now;
    _busyFrame = true;
    _processFrame(image).whenComplete(() => _busyFrame = false);
  }

  Future<void> _processFrame(CameraImage image) async {
    final rotation = _cameraDescription?.sensorOrientation ?? 0;

    final result = await LandmarkStream.extract(
      image,
      rotationDegrees: rotation,
      mirror: _isFrontCamera, // ให้ตรงกับ FLIP = True ตอนเทสต์ใน Python
    );
    if (result == null) {
      debugPrint('[Stream] extract returned null');
      return;
    }
    if (!mounted) return;

    _framesSeen++;
    if (_framesSeen % 15 == 0) {
      debugPrint('[Stream] frames=$_framesSeen pose=${result.poseDetected} '
          'hands=${result.handsDetected} buffer=${_frameBuffer.length}');
    }

    _frameBuffer.add(result.vector);
    if (_frameBuffer.length > 30) _frameBuffer.removeAt(0);

    if (result.handsDetected == 0) {
      _recentPreds.clear();
      if (_liveGuess != null) {
        setState(() {
          _liveGuess = null;
          _liveConfidence = 0;
        });
      }
      return;
    }

    if (_frameBuffer.length < 30) return;

    final r = _classifier!.predict(_frameBuffer);
    setState(() {
      _liveGuess = r.label;
      _liveConfidence = r.confidence;
    });

    final predIndex = _classifier!.labels.indexOf(r.label);
    _recentPreds.add(predIndex);
    if (_recentPreds.length > _stableCount) _recentPreds.removeAt(0);

    final stable = _recentPreds.length == _stableCount &&
        _recentPreds.toSet().length == 1;
    if (stable && r.confidence > _threshold) {
      _onWordDetected(r.label, r.confidence);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive) {
      if (_controller != null) {
        _disposeController().then((_) {
          if (mounted) setState(() {});
        });
      }
    } else if (state == AppLifecycleState.resumed) {
      if (_controller == null && !_cameraLoading && _cameraError == null) {
        _initCamera();
      }
    }
  }

  void _switchCamera() {
    _isFrontCamera = !_isFrontCamera;
    _frameBuffer.clear();
    _recentPreds.clear();
    _initCamera();
  }

  void _toggleTranslating() {
    setState(() => _isTranslating = !_isTranslating);
    if (_isTranslating) {
      _startStream();
    } else {
      _stopStream();
      _frameBuffer.clear();
      _recentPreds.clear();
    }
  }

  void _clearText() {
    setState(() => _sentenceWords.clear());
  }

  void _onWordDetected(String word, double confidence) {
    final isNew = _sentenceWords.isEmpty || _sentenceWords.last != word;
    if (isNew) _speak(word);
    setState(() {
      if (isNew) {
        _sentenceWords.add(word);
        if (_sentenceWords.length > 5) _sentenceWords.removeAt(0);
      }
      _currentConfidence = confidence;
    });
    _recentPreds.clear();
    // ล้างเฟรมเก่า: ต้องเก็บ 30 เฟรมใหม่ก่อนทายคำถัดไป กันคำที่ออกตามมาจากท่าเดิม/ท่าเปลี่ยน
    _frameBuffer.clear();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tts.stop();
    _disposeController(notify: false); // ห้าม setState ใน dispose()
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sentence = _sentenceWords.join(' ');

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(child: _buildCameraPreview()),
          if (_controller != null)
            const Positioned.fill(child: Center(child: _HandDetectionFrame())),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(child: _buildTopBar(context)),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              top: false,
              child: _buildTranscriptPanel(sentence),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCameraPreview() {
    final c = _controller;

    if (c != null && c.value.isInitialized) {
      final size = c.value.previewSize!;
      return ClipRect(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: size.height,
            height: size.width,
            child: CameraPreview(c),
          ),
        ),
      );
    }

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF2B1B26), Color(0xFF120A10)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Center(
        child: _cameraLoading
            ? const CircularProgressIndicator(color: Colors.white54)
            : Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.videocam_off_rounded,
                  size: 56, color: Colors.white.withOpacity(0.5)),
              const SizedBox(height: 12),
              Text(
                _cameraError ?? 'กล้องไม่พร้อมใช้งาน',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 14),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _initCamera,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('ลองใหม่'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    final live = _isTranslating && _controller != null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Row(
        children: [
          _circleIconButton(
            icon: Icons.close_rounded,
            onTap: () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.35),
                borderRadius: BorderRadius.circular(30),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  LivePulseDot(
                    size: 8,
                    color: live ? AppColors.liveAccent : Colors.grey,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      _classifierLoading
                          ? 'กำลังโหลดโมเดล...'
                          : (live
                          ? (_liveGuess != null
                          ? 'เดา: $_liveGuess (${(_liveConfidence * 100).toStringAsFixed(0)}%)'
                          : 'ยกมือเข้ากรอบกล้อง')
                          : 'หยุดชั่วคราว'),
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          _circleIconButton(
            icon: Icons.cameraswitch_rounded,
            onTap: _switchCamera,
          ),
        ],
      ),
    );
  }

  Widget _circleIconButton({required IconData icon, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.35),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: Colors.white, size: 20),
      ),
    );
  }

  Widget _buildTranscriptPanel(String sentence) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.25),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'ข้อความที่แปลได้',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
              const Spacer(),
              if (sentence.isNotEmpty)
                Text(
                  'ความมั่นใจ ${(_currentConfidence * 100).clamp(0, 100).toStringAsFixed(0)}%',
                  style: const TextStyle(fontSize: 11, color: AppColors.liveAccent),
                ),
            ],
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Text(
              sentence.isEmpty ? 'ทำท่ามือในกรอบกล้อง เพื่อเริ่มแปล...' : sentence,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: sentence.isEmpty ? AppColors.textSecondary : AppColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _actionButton(
                icon: _isTranslating ? Icons.pause_rounded : Icons.play_arrow_rounded,
                label: _isTranslating ? 'หยุดชั่วคราว' : 'เริ่มแปล',
                onTap: _toggleTranslating,
                filled: true,
              ),
              const SizedBox(width: 10),
              _actionButton(
                icon: _speakAloud ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                label: 'อ่านออกเสียง',
                onTap: () => setState(() => _speakAloud = !_speakAloud),
              ),
              const SizedBox(width: 10),
              _actionButton(
                icon: Icons.refresh_rounded,
                label: 'ล้างข้อความ',
                onTap: _clearText,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _actionButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool filled = false,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: filled ? AppColors.primaryDark : AppColors.surfaceMuted,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            children: [
              Icon(icon, size: 18, color: filled ? Colors.white : AppColors.primaryDark),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 10.5,
                  color: filled ? Colors.white : AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HandDetectionFrame extends StatelessWidget {
  const _HandDetectionFrame();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 240,
      height: 240,
      child: CustomPaint(
        painter: _CornerFramePainter(color: AppColors.liveAccent),
      ),
    );
  }
}

class _CornerFramePainter extends CustomPainter {
  final Color color;
  _CornerFramePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    const len = 28.0;

    canvas.drawLine(const Offset(0, 0), const Offset(len, 0), paint);
    canvas.drawLine(const Offset(0, 0), const Offset(0, len), paint);
    canvas.drawLine(Offset(size.width, 0), Offset(size.width - len, 0), paint);
    canvas.drawLine(Offset(size.width, 0), Offset(size.width, len), paint);
    canvas.drawLine(Offset(0, size.height), Offset(len, size.height), paint);
    canvas.drawLine(Offset(0, size.height), Offset(0, size.height - len), paint);
    canvas.drawLine(Offset(size.width, size.height), Offset(size.width - len, size.height), paint);
    canvas.drawLine(Offset(size.width, size.height), Offset(size.width, size.height - len), paint);
  }

  @override
  bool shouldRepaint(covariant _CornerFramePainter oldDelegate) => false;
}