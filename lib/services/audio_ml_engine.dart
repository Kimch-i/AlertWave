import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle; // To read the CSV file
import 'package:record/record.dart';
import 'package:supabase_flutter/supabase_flutter.dart'; // To talk to the database
import 'package:tflite_flutter/tflite_flutter.dart';
import 'alert_service.dart';

import 'dart:math' as math;

class AudioMLEngine extends ChangeNotifier {
  final AudioRecorder _audioRecorder = AudioRecorder();
  Interpreter? _interpreter;
  StreamSubscription? _audioStream;

  bool isVibrationEnabled = true; // Global variable to track vibration setting
  bool isFlashEnabled = true;
  bool isListening = false;
  List<double> _audioBuffer = [];
  final int _requiredSamples = 15600;

  // A list to hold the 521 real sound names from the CSV
  List<String> _labels = [];

  List<Map<String, String>> recentAlerts = [];

  List<String> targetLabels = [
    'Baby cry',
    'Car horn',
    'Knock',
    'Clapping',
    'Speech',
    'Bang',
    'Smash, crash',
    'Breaking',
    'Bicycle bell',
    'Emergency Siren',
  ];

  Future<void> initialize() async {
    _interpreter = await Interpreter.fromAsset('assets/ml/yamnet.tflite');
    await _loadLabels(); // Call the function to read the CSV when app starts
    await syncSettings(); // Fetch user settings from Supabase when app starts
  }

  // Reads the CSV and extracts the names of the sounds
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

    ByteData byteData = ByteData.sublistView(data);
    List<double> floatChunk = [];
    double sumSquares = 0.0; // Variable to track volume

    for (int i = 0; i < byteData.lengthInBytes; i += 2) {
      int sample = byteData.getInt16(i, Endian.little);
      double normalizedSample = sample / 32768.0;
      floatChunk.add(normalizedSample);

      // Square the sample for our volume math
      sumSquares += (normalizedSample * normalizedSample);
    }

    // Calculate the RMS (Root Mean Square) volume level
    double rms = math.sqrt(sumSquares / floatChunk.length);

    // Determine the rough proximity based on the volume
    String proximity = "Distant";
    if (rms > 0.15) {
      proximity = "Very Close";
    } else if (rms > 0.05) {
      proximity = "Nearby";
    }

    _audioBuffer.addAll(floatChunk);

    if (_audioBuffer.length >= _requiredSamples) {
      List<double> inputAudio = _audioBuffer.sublist(0, _requiredSamples);
      _audioBuffer = _audioBuffer.sublist(_requiredSamples);

      var input = [inputAudio];
      var output = List.filled(1 * 521, 0.0).reshape([1, 521]);
      _interpreter!.run(input, output);

      // Pass the proximity data to the analyzer!
      _analyzeResults(output[0], proximity);
    }
  }

  // 1. THE FUZZY MATCHER (Translates AI gibberish to your clean UI labels)
  bool _isSoundMatch(String yamnetLabel, String userTarget) {
    String aiSound = yamnetLabel.toLowerCase();
    String target = userTarget.toLowerCase();

    if (target.contains('car horn')) {
      return aiSound.contains('horn') ||
          aiSound.contains('honk') ||
          aiSound.contains('car alarm');
    }
    if (target.contains('baby cry')) {
      return aiSound.contains('baby') ||
          aiSound.contains('cry') ||
          aiSound.contains('sobbing');
    }
    if (target.contains('knock')) {
      return aiSound.contains('knock') ||
          aiSound.contains('wood') ||
          aiSound.contains('tap');
    }
    if (target.contains('speech')) {
      return aiSound.contains('speech') ||
          aiSound.contains('conversation') ||
          aiSound.contains('voice');
    }
    if (target.contains('clapping')) {
      return aiSound.contains('clap') || aiSound.contains('applause');
    }
    if (target.contains('loud bang')) {
      return aiSound.contains('bang') ||
          aiSound.contains('pop') ||
          aiSound.contains('explosion');
    }
    if (target.contains('crash')) {
      return aiSound.contains('smash') || aiSound.contains('crash');
    }
    if (target.contains('breaking')) {
      return aiSound.contains('breaking') ||
          aiSound.contains('shatter') ||
          aiSound.contains('glass');
    }
    if (target.contains('bicycle bell')) {
      return aiSound.contains('bicycle bell') ||
          aiSound.contains('ding') ||
          aiSound.contains('chime');
    }
    if (target.contains('siren')) {
      return aiSound.contains('siren') ||
          aiSound.contains('police') ||
          aiSound.contains('ambulance') ||
          aiSound.contains('fire engine') ||
          aiSound.contains('fire truck');
    }

    // Fallback for exact matches
    return aiSound == target;
  }

  // 2. THE UPDATED ANALYZER
  void _analyzeResults(List<double> probabilities, String proximity) {
    String bestTargetSound = "";
    double bestTargetScore = 0.0;

    // Loop through all 521 sounds YAMNet just heard
    for (int i = 0; i < probabilities.length; i++) {
      if (i >= _labels.length) break;

      String yamnetSoundName = _labels[i];
      double score = probabilities[i];

      // Loop through the sounds the user actually turned ON in Settings
      for (String target in targetLabels) {
        // Use our new fuzzy matcher to see if the AI sound matches the user's target
        if (_isSoundMatch(yamnetSoundName, target)) {
          // DYNAMIC SENSITIVITY:
          // Cries and Horns are fast/quiet, so we make the AI highly sensitive to them (15%)
          // Speech is constant, so we require a high confidence (50%)
          double requiredThreshold = 0.25; // Default for Claps/Knocks

          if (target.contains('Speech')) {
            requiredThreshold = 0.50;
          } else if (target.contains('Car horn') ||
              target.contains('Baby cry') ||
              target.contains('Loud Bang') ||
              target.contains('Bicycle Bell') ||
              target.contains('Breaking') ||
              target.contains('Crash') ||
              target.contains('Siren')) {
            requiredThreshold = 0.15; // Extremely sensitive!
          }

          // If it passes the threshold, save it!
          if (score > requiredThreshold && score > bestTargetScore) {
            bestTargetScore = score;
            bestTargetSound =
                target; // We save YOUR clean label (e.g. "Car horn")
          }
        }
      }
    }

    // Fire the alert!
    if (bestTargetSound.isNotEmpty) {
      print(
        "ALERT: $bestTargetSound detected! ($proximity) Confidence: ${(bestTargetScore * 100).toStringAsFixed(1)}%",
      );

      AlertService.fireAlert(
        bestTargetSound,
        vibrationEnabled: isVibrationEnabled,
        flashEnabled: isFlashEnabled,
      );

      _addAlertToHistory(bestTargetSound, proximity: proximity);
    }
  }

  // Added {String proximity = "Unknown"} so it can accept the distance
  Future<void> _addAlertToHistory(
    String sound, {
    String proximity = "Unknown",
  }) async {
    // 2. Update the local UI list so the user sees the proximity instantly
    recentAlerts.insert(0, {
      "sound": sound,
      "time": "Just now",
      "proximity": proximity,
    });
    notifyListeners();

    // 3. Send it securely to the cloud database
    try {
      final userId = Supabase.instance.client.auth.currentUser?.id;
      if (userId != null) {
        await Supabase.instance.client.from('alerts').insert({
          'user_id': userId,
          'sound_type': sound,
          'proximity': proximity,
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

  // Fetches the user's custom settings from Supabase
  Future<void> syncSettings() async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) return;

    try {
      final data = await Supabase.instance.client
          .from('user_settings')
          .select()
          .eq('user_id', userId)
          .maybeSingle();

      if (data != null) {
        isVibrationEnabled = data['vibration_enabled'] ?? true;
        isFlashEnabled = data['flash_enabled'] ?? true;
        List<dynamic> fetchedSounds = data['target_sounds'] ?? [];
        if (fetchedSounds.isNotEmpty) {
          // Intercept old database strings and clean them up!
          targetLabels = fetchedSounds.map((e) {
            String sound = e.toString();
            if (sound == 'Baby cry, infant cry') return 'Baby cry';
            return sound;
          }).toList();

          print("Synced settings! Now listening for: $targetLabels");
          notifyListeners();
        }
      }
    } catch (e) {
      print("Could not sync settings from Supabase: $e");
    }
  }
}
