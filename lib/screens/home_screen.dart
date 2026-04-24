import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/audio_ml_engine.dart';
import 'settings_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({Key? key}) : super(key: key);

  String _formatTime(String? timestamp) {
    if (timestamp == null) return "Just now";
    try {
      DateTime dt = DateTime.parse(timestamp).toLocal();
      int hour = dt.hour;
      String period = hour >= 12 ? 'PM' : 'AM';
      if (hour > 12) hour -= 12;
      if (hour == 0) hour = 12;
      String minute = dt.minute.toString().padLeft(2, '0');
      return '$hour:$minute $period';
    } catch (e) {
      return "Recently";
    }
  }

  @override
  Widget build(BuildContext context) {
    final mlEngine = context.watch<AudioMLEngine>();
    final isListening = mlEngine.isListening;

    final alertStream = Supabase.instance.client
        .from('alerts')
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: false);

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA), // Soft off-white background
      body: Column(
        children: [
          // -----------------------------------------
          // TOP SECTION: Modern Gradient Header
          // -----------------------------------------
          AnimatedContainer(
            duration: const Duration(milliseconds: 500),
            height: 380,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isListening
                    ? [
                        const Color(0xFF11998E),
                        const Color(0xFF38EF7D),
                      ] // Active Green Gradient
                    : [
                        const Color(0xFF2B95E0),
                        const Color(0xFF14569D),
                      ], // Idle Blue Gradient
              ),
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(50),
                bottomRight: Radius.circular(50),
              ),
              boxShadow: [
                BoxShadow(
                  color: (isListening ? Colors.green : Colors.blue).withOpacity(
                    0.4,
                  ),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: SafeArea(
              child: Stack(
                children: [
                  // Settings Button
                  Positioned(
                    top: 10,
                    right: 20,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        shape: BoxShape.circle,
                      ),
                      child: IconButton(
                        icon: const Icon(
                          Icons.settings_outlined,
                          color: Colors.white,
                          size: 26,
                        ),
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const SettingsScreen(),
                            ),
                          );
                        },
                      ),
                    ),
                  ),

                  // Center Control
                  Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          isListening ? 'ACTIVE' : 'STANDBY',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 16,
                            letterSpacing: 2.0,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 30),

                        // The Big Interactive Power Button
                        GestureDetector(
                          onTap: () => mlEngine.toggleListening(),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 300),
                            width: 130,
                            height: 130,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white,
                              boxShadow: [
                                if (isListening)
                                  BoxShadow(
                                    color: Colors.white.withOpacity(0.6),
                                    blurRadius: 30,
                                    spreadRadius: 10,
                                  ),
                              ],
                            ),
                            child: Icon(
                              isListening ? Icons.mic : Icons.mic_off,
                              size: 60,
                              color: isListening
                                  ? const Color(0xFF11998E)
                                  : Colors.grey.shade400,
                            ),
                          ),
                        ),
                        const SizedBox(height: 30),
                        Text(
                          isListening
                              ? 'Listening for alerts...'
                              : 'Tap mic to start',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // -----------------------------------------
          // BOTTOM SECTION: Modern Alert Cards
          // -----------------------------------------
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(25, 30, 25, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Recent Activity',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF2C3E50),
                    ),
                  ),
                  const SizedBox(height: 20),

                  Expanded(
                    child: StreamBuilder<List<Map<String, dynamic>>>(
                      stream: alertStream,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }

                        if (snapshot.hasError) {
                          return Center(
                            child: Text('Error: ${snapshot.error}'),
                          );
                        }

                        final alerts = snapshot.data ?? [];
                        if (alerts.isEmpty) {
                          return Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.notifications_off_outlined,
                                  size: 60,
                                  color: Colors.grey.shade300,
                                ),
                                const SizedBox(height: 15),
                                const Text(
                                  "No sounds detected yet.",
                                  style: TextStyle(
                                    color: Colors.grey,
                                    fontSize: 16,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }

                        return ListView.builder(
                          physics: const BouncingScrollPhysics(),
                          itemCount: alerts.length,
                          itemBuilder: (context, index) {
                            final alertData = alerts[index];
                            final soundName =
                                alertData['sound_type'] ?? 'Unknown Sound';
                            final proximity =
                                alertData['proximity'] ?? 'Unknown';
                            final timeString = _formatTime(
                              alertData['created_at'],
                            );

                            bool isClose = proximity == 'Very Close';

                            return Container(
                              margin: const EdgeInsets.only(bottom: 15),
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(20),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.04),
                                    blurRadius: 10,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color:
                                          (isClose
                                                  ? Colors.redAccent
                                                  : const Color(0xFF2B95E0))
                                              .withOpacity(0.1),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      isClose
                                          ? Icons.warning_rounded
                                          : Icons.notifications_active,
                                      color: isClose
                                          ? Colors.redAccent
                                          : const Color(0xFF2B95E0),
                                      size: 24,
                                    ),
                                  ),
                                  const SizedBox(width: 18),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          soundName,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 17,
                                            color: Color(0xFF2C3E50),
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            Text(
                                              timeString,
                                              style: TextStyle(
                                                color: Colors.grey.shade600,
                                                fontSize: 13,
                                              ),
                                            ),
                                            if (proximity.isNotEmpty &&
                                                proximity != 'Unknown') ...[
                                              const SizedBox(width: 8),
                                              Container(
                                                width: 4,
                                                height: 4,
                                                decoration: BoxDecoration(
                                                  color: Colors.grey.shade400,
                                                  shape: BoxShape.circle,
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                proximity,
                                                style: TextStyle(
                                                  color: isClose
                                                      ? Colors.redAccent
                                                      : Colors.grey.shade600,
                                                  fontSize: 13,
                                                  fontWeight: isClose
                                                      ? FontWeight.bold
                                                      : FontWeight.normal,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
