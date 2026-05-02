import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:mailer/mailer.dart';
import 'package:mailer/smtp_server.dart';
import '../services/audio_ml_engine.dart';
import '../widget/bottom_nav.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({Key? key}) : super(key: key);

  @override
  _HomeScreenState createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // Formatting Helper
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

  IconData _getIconForSound(String soundName) {
    final name = soundName.toLowerCase();
    if (name.contains('car')) return Icons.directions_car_rounded;
    if (name.contains('clap')) return Icons.sign_language_rounded;
    if (name.contains('speech') || name.contains('voice'))
      return Icons.record_voice_over_rounded;
    if (name.contains('knock')) return Icons.door_front_door_rounded;
    if (name.contains('baby')) return Icons.child_care_rounded;

    if (name.contains('siren'))
      return Icons.warning_rounded; // Warning triangle for sirens
    if (name.contains('bell'))
      return Icons.directions_bike_rounded; // Bicycle icon
    if (name.contains('bang') ||
        name.contains('crash') ||
        name.contains('breaking')) {
      return Icons.flash_on_rounded; // Lightning bolt for sudden impacts
    }
    return Icons.notifications_active_rounded;
  }

  // ------------------------------------------------------------------------
  // SOS LOGIC (Silent Background Email)
  // ------------------------------------------------------------------------
  Future<void> _triggerSOSWorkflow() async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) return;

    // 1. Get the Emergency Email from Supabase
    final data = await Supabase.instance.client
        .from('user_settings')
        .select('emergency_email')
        .eq('user_id', userId)
        .maybeSingle();
    final String targetEmail = data?['emergency_email'] ?? '';

    if (targetEmail.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please add an Emergency Email in Settings first!'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    // 2. Show the Confirmation Dialog
    _showSOSConfirmDialog(targetEmail);
  }

  void _showSOSConfirmDialog(String targetEmail) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Row(
            children: [
              Icon(Icons.warning_rounded, color: Colors.redAccent, size: 30),
              SizedBox(width: 10),
              Text(
                'SEND SOS?',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.redAccent,
                ),
              ),
            ],
          ),
          content: const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'This will fetch your location and recent sound alerts, and silently send an emergency email to your trusted contact.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: Color(0xFF2C3E50)),
              ),
              SizedBox(height: 20),
              Text(
                'Are you sure you want to proceed?',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.redAccent,
                ),
              ),
            ],
          ),
          actionsAlignment: MainAxisAlignment.spaceEvenly,
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text(
                'Cancel',
                style: TextStyle(
                  color: Colors.grey,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 10,
                ),
              ),
              onPressed: () {
                Navigator.pop(dialogContext); // Close dialog immediately
                _executeSilentSOS(targetEmail); // Send email in background!
              },
              child: const Text(
                'CONFIRM NOW',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _executeSilentSOS(String targetEmail) async {
    // Show a loading indicator so the user knows it's working
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Transmitting SOS in the background...'),
        backgroundColor: Color(0xFF2B95E0),
        duration: Duration(seconds: 4),
      ),
    );

    try {
      // 1. Get GPS Location
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      String locationString =
          "Location unavailable. The user may not have granted GPS permissions.";
      if (permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always) {
        Position position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
        );
        locationString =
            "https://www.google.com/maps/search/?api=1&query=${position.latitude},${position.longitude}";
      }

      // 2. Get Last 10 Alerts
      final userId = Supabase.instance.client.auth.currentUser?.id;
      final alerts = await Supabase.instance.client
          .from('alerts')
          .select()
          .eq('user_id', userId!)
          .order('created_at', ascending: false)
          .limit(10);

      String alertLogs = "Recent AlertWave Activity:\n\n";
      for (var alert in alerts) {
        alertLogs +=
            "- ${alert['sound_type']} (${alert['proximity']}) at ${_formatTime(alert['created_at'])}\n";
      }

      // 3. Prepare the Email Credentials from .env
      final String senderEmail = dotenv.env['SOS_EMAIL'] ?? '';
      final String senderPassword = dotenv.env['SOS_PASSWORD'] ?? '';

      if (senderEmail.isEmpty || senderPassword.isEmpty) {
        throw 'System email credentials are not configured in the .env file.';
      }

      // 4. Construct the Email Message
      final smtpServer = gmail(senderEmail, senderPassword);

      final message = Message()
        ..from = Address(senderEmail, 'AlertWave SOS System')
        ..recipients.add(targetEmail)
        ..subject = 'EMERGENCY SOS FROM ALERTWAVE'
        ..text =
            "I need help. My AlertWave app triggered an SOS.\n\n"
            "MY LOCATION:\n$locationString\n\n"
            "$alertLogs";

      // 5. Send it silently!
      await send(message, smtpServer);

      // 6. Notify the user it was successful
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white),
                SizedBox(width: 10),
                Text('SOS transmitted successfully!'),
              ],
            ),
            backgroundColor: Color(0xFF2B95E0), // Kept this one brand blue!
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('SOS Transmission Failed: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final mlEngine = context.watch<AudioMLEngine>();
    final isListening = mlEngine.isListening;

    final alertStream = Supabase.instance.client
        .from('alerts')
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: false)
        .limit(10);

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _triggerSOSWorkflow,
        backgroundColor: Colors.redAccent,
        icon: const Icon(Icons.emergency_share_rounded, color: Colors.white),
        label: const Text(
          'SOS',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
            fontSize: 16,
          ),
        ),
      ),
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
                // RESTORED: Beautiful glowing green for active, brand blue for standby!
                colors: isListening
                    ? [const Color(0xFF11998E), const Color(0xFF38EF7D)]
                    : [const Color(0xFF2B95E0), const Color(0xFF14569D)],
              ),
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(50),
                bottomRight: Radius.circular(50),
              ),
              boxShadow: [
                BoxShadow(
                  // RESTORED: Green shadow glow when active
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
                              // RESTORED: Green mic icon when active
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
                            child: CircularProgressIndicator(
                              color: Color(0xFF2B95E0),
                            ),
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
                            String soundName =
                                alertData['sound_type'] ?? 'Unknown Sound';
                            if (soundName == 'Baby cry, infant cry') {
                              soundName = 'Baby cry';
                            }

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
                                      _getIconForSound(soundName),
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
      bottomNavigationBar: const CustomBottomNav(currentIndex: 0),
    );
  }
}
