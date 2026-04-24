import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/audio_ml_engine.dart';
import '../screens/auth/login_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({Key? key}) : super(key: key);

  @override
  _SettingsScreenState createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _isLoading = false;

  bool _flashEnabled = true;
  bool _vibrationEnabled = true;
  List<String> _selectedSounds = [];

  final List<String> _availableSounds = [
    'Baby cry, infant cry',
    'Car horn',
    'Knock',
    'Clapping',
    'Speech',
  ];

  @override
  void initState() {
    super.initState();
    _loadCurrentSettings();
  }

  void _loadCurrentSettings() {
    final mlEngine = Provider.of<AudioMLEngine>(context, listen: false);
    setState(() {
      _selectedSounds = List.from(mlEngine.targetLabels);
      _vibrationEnabled = mlEngine.isVibrationEnabled;
      _flashEnabled = mlEngine.isFlashEnabled;
    });
  }

  Future<void> _saveSettings() async {
    setState(() => _isLoading = true);

    try {
      final userId = Supabase.instance.client.auth.currentUser?.id;
      if (userId == null) throw Exception("Not logged in");

      await Supabase.instance.client.from('user_settings').upsert({
        'user_id': userId,
        'flash_enabled': _flashEnabled,
        'vibration_enabled': _vibrationEnabled,
        'target_sounds': _selectedSounds,
        'updated_at': DateTime.now().toIso8601String(),
      });

      if (mounted) {
        await Provider.of<AudioMLEngine>(context, listen: false).syncSettings();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Settings Saved!'),
            backgroundColor: Color(0xFF11998E),
            behavior: SnackBarBehavior.floating,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to save: $e'),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ADDED: The secure Supabase Sign Out function
  Future<void> _signOut() async {
    try {
      // Tell Supabase to destroy the active session
      await Supabase.instance.client.auth.signOut();

      if (mounted) {
        // Stop the ML engine from listening when they log out
        Provider.of<AudioMLEngine>(context, listen: false).stopListening();

        // Navigate back to the Login Screen AND clear the back-button history
        // so they can't just swipe back into the app!
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) => const LoginScreen()),
          (route) => false,
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error signing out: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFF2C3E50)),
        title: const Text(
          'Preferences',
          style: TextStyle(
            color: Color(0xFF2C3E50),
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF2B95E0)),
            )
          : ListView(
              padding: const EdgeInsets.all(25),
              physics: const BouncingScrollPhysics(),
              children: [
                _buildSectionTitle('HARDWARE ALERTS'),
                const SizedBox(height: 10),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.03),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      SwitchListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 5,
                        ),
                        title: const Text(
                          'Flash Notification',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: const Text(
                          'Trigger camera LED',
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                        value: _flashEnabled,
                        activeColor: const Color(0xFF11998E),
                        onChanged: (val) => setState(() => _flashEnabled = val),
                      ),
                      Divider(
                        height: 1,
                        color: Colors.grey.shade200,
                        indent: 20,
                        endIndent: 20,
                      ),
                      SwitchListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 5,
                        ),
                        title: const Text(
                          'Vibration',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: const Text(
                          'Haptic feedback on alert',
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                        value: _vibrationEnabled,
                        activeColor: const Color(0xFF11998E),
                        onChanged: (val) =>
                            setState(() => _vibrationEnabled = val),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 35),
                _buildSectionTitle('ACTIVE SOUND FILTERS'),
                const SizedBox(height: 10),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.03),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    children: _availableSounds.asMap().entries.map((entry) {
                      int idx = entry.key;
                      String sound = entry.value;
                      return Column(
                        children: [
                          CheckboxListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 5,
                            ),
                            title: Text(
                              sound,
                              style: const TextStyle(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            activeColor: const Color(0xFF11998E),
                            checkboxShape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(5),
                            ),
                            value: _selectedSounds.contains(sound),
                            onChanged: (bool? checked) {
                              setState(() {
                                if (checked == true) {
                                  _selectedSounds.add(sound);
                                } else {
                                  _selectedSounds.remove(sound);
                                }
                              });
                            },
                          ),
                          if (idx < _availableSounds.length - 1)
                            Divider(
                              height: 1,
                              color: Colors.grey.shade200,
                              indent: 20,
                              endIndent: 20,
                            ),
                        ],
                      );
                    }).toList(),
                  ),
                ),

                const SizedBox(height: 40),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2C3E50),
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                    elevation: 5,
                    shadowColor: const Color(0xFF2C3E50).withOpacity(0.5),
                  ),
                  onPressed: _saveSettings,
                  child: const Text(
                    'Save Configuration',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                // ADDED: The modern Sign Out Button
                TextButton.icon(
                  onPressed: _signOut,
                  icon: const Icon(
                    Icons.logout_rounded,
                    color: Colors.redAccent,
                  ),
                  label: const Text(
                    'Sign Out',
                    style: TextStyle(
                      color: Colors.redAccent,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.1,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 5),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.bold,
          color: Colors.grey.shade600,
          letterSpacing: 1.5,
        ),
      ),
    );
  }
}
