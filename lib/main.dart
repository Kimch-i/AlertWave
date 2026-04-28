import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:provider/provider.dart';

import 'screens/auth/login_screen.dart';
import 'screens/home_screen.dart';
import 'services/audio_ml_engine.dart';

import 'package:permission_handler/permission_handler.dart';
import 'services/background_service.dart';

import 'screens/splash_screen.dart'; // You already had this, perfect!

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Ask the user for Permission
  await Permission.microphone.request();
  await Permission.notification.request();

  // Prepare the background service
  await initializeBackgroundService();

  // Load environment variables
  await dotenv.load(fileName: ".env");

  // Initialize Supabase
  await Supabase.initialize(
    url: dotenv.get('SUPABASE_URL'),
    anonKey: dotenv.get('SUPABASE_ANON_KEY'),
  );

  runApp(
    MultiProvider(
      providers: [ChangeNotifierProvider(create: (_) => AudioMLEngine())],
      child: const AlertWaveApp(),
    ),
  );
}

class AlertWaveApp extends StatelessWidget {
  const AlertWaveApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AlertWave',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primaryColor: const Color(0xFF2B95E0),
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2B95E0)),
        scaffoldBackgroundColor: Colors.white,
      ),
      // THIS IS THE ONLY LINE THAT CHANGED:
      home: const SplashScreen(),
    );
  }
}
