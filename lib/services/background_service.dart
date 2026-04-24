import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

// 1. Initialize the Background Service
Future<void> initializeBackgroundService() async {
  final service = FlutterBackgroundService();

  const AndroidNotificationChannel channel = AndroidNotificationChannel(
    'alertwave_foreground', // id
    'AlertWave Sensory Alerts', // title
    description: 'Actively listening for environmental sounds.',
    importance: Importance.low, // Low importance so it doesn't constantly beep
  );

  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  await flutterLocalNotificationsPlugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >()
      ?.createNotificationChannel(channel);

  await service.configure(
    androidConfiguration: AndroidConfiguration(
      onStart: onStart, // The function to run when the service boots up
      autoStart: false, // We only want it to start when the user taps "ON"
      isForegroundMode: true,
      notificationChannelId: 'alertwave_foreground',
      initialNotificationTitle: 'AlertWave is Active',
      initialNotificationContent: 'Listening for alerts in the background...',
      foregroundServiceNotificationId: 888,
    ),
    iosConfiguration: IosConfiguration(autoStart: false, onForeground: onStart),
  );
}

// 2. The Headless Task that runs in the background
@pragma('vm:entry-point')
void onStart(ServiceInstance service) async {
  DartPluginRegistrant.ensureInitialized();

  // This is where we will eventually initialize the YAMNet TFLite model
  // so it can listen to the mic even when the screen is locked!

  // Listen for a command from the UI to stop the service
  service.on('stopService').listen((event) {
    service.stopSelf();
  });

  // A simple loop just to prove the background service is alive
  Timer.periodic(const Duration(seconds: 5), (timer) async {
    print("Background Service is alive and running!");

    // You can update the lock screen notification text dynamically!
    if (service is AndroidServiceInstance) {
      service.setForegroundNotificationInfo(
        title: "AlertWave",
        content: "Still listening for sounds... ${DateTime.now().second}",
      );
    }
  });
}
