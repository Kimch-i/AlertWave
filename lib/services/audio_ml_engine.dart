import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show rootBundle; // ADDED: To read the CSV file
import 'package:record/record.dart';
import 'package:supabase_flutter/supabase_flutter.dart'; // ADDED: To talk to the database
import 'package:tflite_flutter/tflite_flutter.dart';
import 'alert_service.dart';

class AudioMLEngine extends ChangeNotifier {
  final AudioRecorder _audioRecorder = AudioRecorder();
  Interpreter? _interpreter;
  StreamSubscription? _audioStream;

  bool isListening = false;
  List<double> _audioBuffer = [];
  final int _requiredSamples = 15600;

  // ADDED: A list to hold the 521 real sound names from the CSV
  List<String> _labels = [];

  List<Map<String, String>> recentAlerts = [];

  List<String> targetLabels = [
    'Baby cry, infant cry',
    'Car horn',
    'Knock',
    'Clapping',
  ];

  Future<void> initialize() async {
    _interpreter = await Interpreter.fromAsset('assets/ml/yamnet.tflite');
    await _loadLabels(); // Call the function to read the CSV when app starts
  }

  // ADDED FUNCTION: Reads the CSV and extracts the names of the sounds
  Future<void> _loadLabels() async {
    final labelData = await rootBundle.loadString(
      'assets/ml/yamnet_class_map.csv',
    );
    List<String> lines = labelData.split('\n');

    // Skip the header row (index 0)
    for (int i = 1; i < lines.length; i++) {
      if (lines[i].trim().isEmpty) continue;
      List<String> columns = lines[i].split(',');
      if (columns.length >= 3) {
        // The display name is in the 3rd column
        _labels.add(columns[2].trim().replaceAll('"', ''));
      }
    }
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
    notifyListeners();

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

    List<double> floatChunk = data.map((byte) => byte / 32768.0).toList();
    _audioBuffer.addAll(floatChunk);

    if (_audioBuffer.length >= _requiredSamples) {
      List<double> inputAudio = _audioBuffer.sublist(0, _requiredSamples);
      _audioBuffer = _audioBuffer.sublist(_requiredSamples);

      var input = [inputAudio];
      var output = List.filled(1 * 521, 0.0).reshape([1, 521]);
      _interpreter!.run(input, output);

      _analyzeResults(output[0]);
    }
  }

  void _analyzeResults(List<double> probabilities) {
    double maxVal = probabilities[0];
    int maxIndex = 0;
    for (int i = 1; i < probabilities.length; i++) {
      if (probabilities[i] > maxVal) {
        maxVal = probabilities[i];
        maxIndex = i;
      }
    }

    // UPDATED: We removed the "Mocked" baby cry.
    // It now uses the maxIndex from TFLite to grab the real word from our CSV list.
    String detectedSound = _labels.isNotEmpty && maxIndex < _labels.length
        ? _labels[maxIndex]
        : "Unknown Sound";

    if (maxVal > 0.80 && targetLabels.contains(detectedSound)) {
      AlertService.fireAlert(detectedSound);
      _addAlertToHistory(detectedSound);
    }
  }

  // UPDATED: Now actually pushes the data to your Supabase table
  Future<void> _addAlertToHistory(String sound) async {
    // 1. Update the UI list instantly so the user sees it
    recentAlerts.insert(0, {"sound": sound, "time": "Just now"});
    notifyListeners();

    // 2. Send it securely to the cloud database
    try {
      final userId = Supabase.instance.client.auth.currentUser?.id;
      if (userId != null) {
        await Supabase.instance.client.from('alerts').insert({
          'user_id': userId,
          'sound_type': sound,
        });
      }
    } catch (e) {
      print("Failed to save alert to database: $e");
    }
  }

  void stopListening() {
    isListening = false;
    _audioStream?.cancel();
    _audioRecorder.stop();
    _audioBuffer.clear();
    notifyListeners();
  }
}
