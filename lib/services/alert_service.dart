import 'package:vibration/vibration.dart';
import 'package:torch_light/torch_light.dart';

class AlertService {
  // Trigger a heavy vibration pattern
  static Future<void> triggerVibration() async {
    bool? hasVibrator = await Vibration.hasVibrator();
    if (hasVibrator == true) {
      // Pattern: wait 0ms, vibrate 500ms, wait 200ms, vibrate 500ms
      Vibration.vibrate(
        pattern: [0, 500, 200, 500],
        intensities: [1, 255, 1, 255],
      );
    }
  }

  // Flash the screen/camera LED
  static Future<void> triggerFlash() async {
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
  static void fireAlert(String soundType) {
    print("ALERT: $soundType detected!");
    triggerVibration();
    triggerFlash();
  }
}
