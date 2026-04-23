import 'package:vibration/vibration.dart';
import 'package:torch_light/torch_light.dart';

class AlertService {
  // It now only accepts a simple True/False
  static Future<void> triggerVibration(bool isEnabled) async {
    if (!isEnabled) return; // If the user turned it off, do nothing!

    bool? hasVibrator = await Vibration.hasVibrator();
    if (hasVibrator == true) {
      // Standard heavy vibration pattern: wait 0ms, vibrate 500ms, wait 200ms, vibrate 500ms
      Vibration.vibrate(pattern: [0, 500, 200, 500]);
    }
  }

  static Future<void> triggerFlash(bool isEnabled) async {
    if (!isEnabled) return; // <--- If they turned it off, do nothing!

    try {
      bool isTorchAvailable = await TorchLight.isTorchAvailable();
      if (isTorchAvailable) {
        await TorchLight.enableTorch();
        await Future.delayed(const Duration(milliseconds: 500));
        await TorchLight.disableTorch();
        await Future.delayed(const Duration(milliseconds: 200));
        await TorchLight.enableTorch();
        await Future.delayed(const Duration(milliseconds: 500));
        await TorchLight.disableTorch();
      }
    } catch (e) {
      print("Could not trigger flash: $e");
    }
  }

  // Master trigger function
  static void fireAlert(
    String soundType, {
    bool vibrationEnabled = true,
    bool flashEnabled = true,
  }) {
    print("ALERT: $soundType detected!");
    triggerVibration(vibrationEnabled);
    triggerFlash(flashEnabled);
  }
}
