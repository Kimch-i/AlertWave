import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:record/record.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'alert_service.dart';

class AudioMlEngine extends ChangeNotifier {
  final AudioRecorder _audioRecorder = AudioRecorder();
  Interpreter? _interpreter;
  StreamSubscription? _audioStream;

  bool isListening = false;
  List<double> _audioBuffer = []; // Buffer to hold audio samples
  final int _requiredSampleRate = 15600; // Required sample rate for the model

  // The latest alerts to show on the Home Screen UI
  List<Map<String, String>> recentAlerts = [];

  // Allowed sounds (e.g., specific sound types that can trigger alerts)
  List<String> targetLabels = [
    'Baby cry',
    'Infant cry',
    'Car horn',
    'Knock',
    'Clapping',
    'Glass Breaking',
  ];

  Future<void> initialize() async {
    _interpreter = await Interpreter.fromAsset('assets/ml/yamnet.tflite');
  }

  Future<void> toggleListening() async {
    if (isListening) {
      stopListening();
    } else {
      if (_interpreter == null) await initialize();
      if (await _audioRecorder.hasPermission()) {
        startListening();
      }
    }
  }

  void startListening() async {
    isListening = true;
    notifyListeners(); // Update UI to reflect listening states

    final stream = await _audioRecorder.startStream(
      const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: 16000,
        numChannels: 1,
      ),
    );

    _audioStream = stream.listen((Uint8List data) {
      _processAudioChunk(data);
    });
  }

  void _processAudioChunk(Uint8List data) {
    if (_interpreter == null) return;

    // Convert 16-bit PCM data to float values
    List<double> floatChunk = data.map((byte) => byte / 32768.0).toList();
    _audioBuffer.addAll(floatChunk);

    // Once we have exaclty enough audio for YAMNet (15600 samples)
    if (_audioBuffer.length >= _requiredSamples) {
      // Extract exactly what we need
      List<double> inputAudio = _audioBuffer.sublist(0, _requiredSamples);

      // Keep the remainder for the next buffer (creates a sliding window effect)
      _audioBuffer = _audioBuffer.sublist(_requiredSamples);

      // Run inference
      var input = [inputAudio];
      var output = List.filled(1 * 521, 0.0).reshape([1, 521]);
      _interpreter!.run(input, output);

      _analyzeResults(output[0]);
    }
  }

  void _analyzeResults(List<double> probabilities) {
    // Find the highest probability
    double maxVal = probabilities[0];
    int maxIndex = 0;
    for (int i = 1; i < probabilities.length; i++) {
      if (probabilities[i] > maxVal) {
        maxVal = probabilities[i];
        maxIndex = i;
      }
    }

    String detectedSound = "Baby's Cry"; // Mocked for UI testing

    if (maxVal > 0.80) {
      // 80% confidence threshold
      AlertService.fireAlert(detectedSound);
      _addAlertToHistory(detectedSound);
    }
  }

  void _addAlertToHistory(String sound) {
    // Add to UI state
    recentAlerts.insert(0, {"sound": sound, "time": "Just now"});
    notifyListeners();

    // For Supabase dataset
  }

  void stopListening() {
    isListening = false;
    _audioStream?.cancel();
    _audioRecorder.stop();
    _audioBuffer.clear();
    notifyListeners(); // Update UI to reflect stopped state
  }
}
