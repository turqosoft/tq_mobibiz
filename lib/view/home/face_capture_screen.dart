import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

/// Opens the front camera, waits until exactly one face is looking at the
/// camera and holds steady for a moment, then takes the photo.
/// Pops with the image path, or null if cancelled or failed.
class FaceCaptureScreen extends StatefulWidget {
  final Duration timeout;
  final Duration holdFor;

  const FaceCaptureScreen({
    Key? key,
    this.timeout = const Duration(seconds: 25),
    this.holdFor = const Duration(milliseconds: 1000),
  }) : super(key: key);

  @override
  State<FaceCaptureScreen> createState() => _FaceCaptureScreenState();
}

class _FaceCaptureScreenState extends State<FaceCaptureScreen> {
  static const double _eyesOpenAbove = 0.5;
  static const double _maxHeadAngle = 15; // degrees

  static const Map<DeviceOrientation, int> _orientations = {
    DeviceOrientation.portraitUp: 0,
    DeviceOrientation.landscapeLeft: 90,
    DeviceOrientation.portraitDown: 180,
    DeviceOrientation.landscapeRight: 270,
  };

  CameraController? _controller;
  CameraDescription? _camera;
  late final FaceDetector _detector;

  bool _busy = false; // a frame is being processed
  bool _finished = false; // capture started or screen closing
  DateTime? _readySince; // when the face last became "good"
  String _message = 'Starting camera...';
  Timer? _timeoutTimer;

  @override
  void initState() {
    super.initState();
    _detector = FaceDetector(
      options: FaceDetectorOptions(
        enableClassification: true, // eye-open probabilities
        performanceMode: FaceDetectorMode.fast,
        minFaceSize: 0.3,
      ),
    );
    _initCamera();
  }

  Future<void> _initCamera() async {
    try {
      final cameras = await availableCameras();
      _camera = cameras.firstWhere(
            (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => throw Exception('No front camera found'),
      );

      final controller = CameraController(
        _camera!,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup:
        Platform.isAndroid ? ImageFormatGroup.nv21 : ImageFormatGroup.bgra8888,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }

      _controller = controller;
      setState(() => _message = 'Look at the camera');

      _timeoutTimer = Timer(widget.timeout, () {
        _fail('Could not capture a clear photo. Please try again.');
      });

      await controller.startImageStream(_processFrame);
    } on CameraException catch (e) {
      _fail(e.code == 'CameraAccessDenied'
          ? 'Camera permission is required'
          : 'Camera error: ${e.description ?? e.code}');
    } catch (e) {
      _fail('Could not start camera: $e');
    }
  }

  Future<void> _processFrame(CameraImage image) async {
    if (_busy || _finished) return;
    _busy = true;

    try {
      final input = _toInputImage(image);
      if (input == null) return;

      final faces = await _detector.processImage(input);
      if (!mounted || _finished) return;

      if (faces.isEmpty) {
        _notReady('Face not detected. Look at the camera');
        return;
      }
      if (faces.length > 1) {
        _notReady('Only one person should be in the frame');
        return;
      }

      final face = faces.first;
      final yaw = face.headEulerAngleY ?? 0;
      final pitch = face.headEulerAngleX ?? 0;
      final left = face.leftEyeOpenProbability;
      final right = face.rightEyeOpenProbability;
      final eyesOpen = left == null ||
          right == null ||
          (left > _eyesOpenAbove && right > _eyesOpenAbove);

      if (!eyesOpen || yaw.abs() > _maxHeadAngle || pitch.abs() > _maxHeadAngle) {
        _notReady('Look straight at the camera with your eyes open');
        return;
      }

      // Good frame: require it to stay good for a moment before capturing
      _readySince ??= DateTime.now();
      if (DateTime.now().difference(_readySince!) >= widget.holdFor) {
        await _capture();
      } else if (mounted) {
        setState(() => _message = 'Hold still...');
      }
    } catch (e) {
      debugPrint('Face capture frame error: $e');
    } finally {
      _busy = false;
    }
  }

  void _notReady(String message) {
    _readySince = null;
    if (mounted) setState(() => _message = message);
  }

  Future<void> _capture() async {
    if (_finished) return;
    _finished = true;
    _timeoutTimer?.cancel();

    try {
      await _controller!.stopImageStream();
      final file = await _controller!.takePicture();
      if (mounted) Navigator.of(context).pop(file.path);
    } catch (e) {
      _finished = false;
      _fail('Could not capture photo: $e');
    }
  }

  void _fail(String message) {
    if (_finished) return;
    _finished = true;
    _timeoutTimer?.cancel();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
    Navigator.of(context).pop(null);
  }

  InputImage? _toInputImage(CameraImage image) {
    final camera = _camera;
    final controller = _controller;
    if (camera == null || controller == null) return null;

    final sensorOrientation = camera.sensorOrientation;
    InputImageRotation? rotation;

    if (Platform.isIOS) {
      rotation = InputImageRotationValue.fromRawValue(sensorOrientation);
    } else if (Platform.isAndroid) {
      var compensation = _orientations[controller.value.deviceOrientation];
      if (compensation == null) return null;
      if (camera.lensDirection == CameraLensDirection.front) {
        compensation = (sensorOrientation + compensation) % 360;
      } else {
        compensation = (sensorOrientation - compensation + 360) % 360;
      }
      rotation = InputImageRotationValue.fromRawValue(compensation);
    }
    if (rotation == null) return null;

    final format = InputImageFormatValue.fromRawValue(image.format.raw);
    if (format == null ||
        (Platform.isAndroid && format != InputImageFormat.nv21) ||
        (Platform.isIOS && format != InputImageFormat.bgra8888)) {
      return null;
    }
    if (image.planes.length != 1) return null;
    final plane = image.planes.first;

    return InputImage.fromBytes(
      bytes: plane.bytes,
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: format,
        bytesPerRow: plane.bytesPerRow,
      ),
    );
  }

  @override
  void dispose() {
    _timeoutTimer?.cancel();
    _finished = true;
    final controller = _controller;
    _controller = null;
    () async {
      try {
        if (controller != null && controller.value.isStreamingImages) {
          await controller.stopImageStream();
        }
      } catch (_) {}
      await controller?.dispose();
    await _detector.close();
    }();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Capture Face'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).pop(null),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 24),
            Expanded(
              child: Center(
                child: (controller != null && controller.value.isInitialized)
                    ? AspectRatio(
                  aspectRatio: 1,
                  child: ClipOval(
                    child: FittedBox(
                      fit: BoxFit.cover,
                      child: SizedBox(
                        width: controller.value.previewSize!.height,
                        height: controller.value.previewSize!.width,
                        child: CameraPreview(controller),
                      ),
                    ),
                  ),
                )
                    : const CircularProgressIndicator(color: Colors.white),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              _message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 18),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}