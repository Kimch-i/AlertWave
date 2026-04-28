import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:async';
import 'dart:math' as math;

import 'auth/login_screen.dart';
import 'home_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({Key? key}) : super(key: key);

  @override
  _SplashScreenState createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    // Start the background routing process immediately
    _routeUser();
  }

  Future<void> _routeUser() async {
    // Wait for 2.5 seconds to show your logo and the sound wave
    await Future.delayed(const Duration(milliseconds: 2500));

    if (!mounted) return;

    // Check if Supabase already has a logged-in user session
    final session = Supabase.instance.client.auth.currentSession;

    // Route them accordingly!
    if (session != null) {
      Navigator.of(
        context,
      ).pushReplacement(MaterialPageRoute(builder: (_) => const HomeScreen()));
    } else {
      Navigator.of(
        context,
      ).pushReplacement(MaterialPageRoute(builder: (_) => const LoginScreen()));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA), // Minimalist background color
      body: Stack(
        children: [
          // CENTER: The static Logo
          Center(
            child: Image.asset(
              'assets/logo/AlertWave.png',
              width: 250,
              height: 250,
              filterQuality: FilterQuality.high,
            ),
          ),

          // BOTTOM: The Animated Sound Wave
          const Positioned(
            bottom: 60,
            left: 0,
            right: 0,
            child: SoundWaveIndicator(),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------------
// CUSTOM SOUND WAVE WIDGET
// ------------------------------------------------------------------------
class SoundWaveIndicator extends StatefulWidget {
  const SoundWaveIndicator({Key? key}) : super(key: key);

  @override
  _SoundWaveIndicatorState createState() => _SoundWaveIndicatorState();
}

class _SoundWaveIndicatorState extends State<SoundWaveIndicator>
    with SingleTickerProviderStateMixin {
  late AnimationController _waveController;

  @override
  void initState() {
    super.initState();
    // Controls the speed of the wave
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void dispose() {
    _waveController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _waveController,
      builder: (context, child) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(7, (index) {
            // Use math.sin to create a smooth wave pattern.
            final double phase = index * 0.6;
            final double height =
                15 +
                15 * math.sin((_waveController.value * 2 * math.pi) + phase);

            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 4),
              width: 5,
              height: height.clamp(6.0, 30.0),
              decoration: BoxDecoration(
                color: const Color(0xFF2B95E0), // Your brand blue
                borderRadius: BorderRadius.circular(10),
              ),
            );
          }),
        );
      },
    );
  }
}
