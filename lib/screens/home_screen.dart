import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/audio_ml_engine.dart';
import 'settings_screen.dart'; // ADDED: Import the new settings screen

class HomeScreen extends StatelessWidget {
  const HomeScreen({Key? key}) : super(key: key);

  // Helper function to format the ugly database timestamp into a pretty "3:45 PM" format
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

    final alertStream = Supabase.instance.client
        .from('alerts')
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: false);

    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          // -----------------------------------------
          // TOP SECTION: The Blue Wave & Toggle Button
          // -----------------------------------------
          Container(
            height: 350,
            decoration: const BoxDecoration(
              color: Color(0xFF2B95E0),
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(40),
                bottomRight: Radius.circular(40),
              ),
            ),
            child: SafeArea(
              // ADDED: A Stack allows us to place the settings icon in the top right
              // while keeping the ON/OFF toggle perfectly centered.
              child: Stack(
                children: [
                  // Layer 1: The Centered Content (Status & Toggle)
                  Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text(
                          'Status',
                          style: TextStyle(color: Colors.white, fontSize: 18),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: mlEngine.isListening
                                ? Colors.tealAccent.withOpacity(0.3)
                                : Colors.white24,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            mlEngine.isListening ? 'Listening...' : 'Paused',
                            style: const TextStyle(
                              color: Colors.white,
                              fontStyle: FontStyle.italic,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        const SizedBox(height: 40),

                        // The Big ON/OFF Toggle Button
                        GestureDetector(
                          onTap: () => mlEngine.toggleListening(),
                          child: Container(
                            width: 140,
                            height: 60,
                            decoration: BoxDecoration(
                              color: mlEngine.isListening
                                  ? Colors.white
                                  : Colors.redAccent,
                              borderRadius: BorderRadius.circular(30),
                            ),
                            child: Row(
                              mainAxisAlignment: mlEngine.isListening
                                  ? MainAxisAlignment.end
                                  : MainAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  child: Text(
                                    mlEngine.isListening ? 'ON' : 'OFF',
                                    style: TextStyle(
                                      color: mlEngine.isListening
                                          ? Colors.green
                                          : Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 22,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Layer 2: The Settings Button (Top Right)
                  Positioned(
                    top: 10,
                    right: 10,
                    child: IconButton(
                      icon: const Icon(
                        Icons.settings,
                        color: Colors.white,
                        size: 28,
                      ),
                      onPressed: () {
                        // Navigate to the Settings Screen
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const SettingsScreen(),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),

          // -----------------------------------------
          // BOTTOM SECTION: Live Database Alert Previews
          // -----------------------------------------
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Alert Previews',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 15),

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
                            child: Text(
                              'Error loading alerts: ${snapshot.error}',
                            ),
                          );
                        }

                        final alerts = snapshot.data ?? [];
                        if (alerts.isEmpty) {
                          return const Center(
                            child: Text(
                              "No alerts yet.\nTurn on the mic to start listening!",
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.grey,
                                fontSize: 16,
                              ),
                            ),
                          );
                        }

                        return ListView.builder(
                          itemCount: alerts.length,
                          itemBuilder: (context, index) {
                            final alertData = alerts[index];
                            final soundName =
                                alertData['sound_type'] ?? 'Unknown Sound';
                            final timeString = _formatTime(
                              alertData['created_at'],
                            );

                            return Container(
                              margin: const EdgeInsets.only(bottom: 15),
                              padding: const EdgeInsets.all(15),
                              decoration: BoxDecoration(
                                color: Colors.grey.shade100,
                                borderRadius: BorderRadius.circular(15),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.notifications_active,
                                    color: Colors.pinkAccent,
                                  ),
                                  const SizedBox(width: 15),
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        timeString,
                                        style: const TextStyle(
                                          color: Colors.grey,
                                          fontSize: 12,
                                        ),
                                      ),
                                      Text(
                                        soundName,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                        ),
                                      ),
                                    ],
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
