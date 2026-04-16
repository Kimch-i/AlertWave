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
  List<double> _audioBuffer = [];
}
