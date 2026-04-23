import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/audio_ml_engine.dart'; // Adjust path if necessary

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({Key? key}) : super(key: key);

  @override
  _SettingsScreenState createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _isLoading = false;

  // UI State Variables
  bool _flashEnabled = true;
  bool _vibrationEnabled = true;
  List<String> _selectedSounds = [];

  // The master list of all sounds the app *can* detect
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

  // Pulls the current state straight from the ML engine so the toggles match
  void _loadCurrentSettings() {
    final mlEngine = Provider.of<AudioMLEngine>(context, listen: false);
    setState(() {
      _selectedSounds = List.from(mlEngine.targetLabels);
      _vibrationEnabled = mlEngine.isVibrationEnabled;
      _flashEnabled = mlEngine.isFlashEnabled;
    });
    // In the future, you can pull flash/vibration states here too!
  }

  // Pushes the new settings to the Supabase Database
  Future<void> _saveSettings() async {
    setState(() => _isLoading = true);

    try {
      final userId = Supabase.instance.client.auth.currentUser?.id;
      if (userId == null) throw Exception("Not logged in");

      // UPSERT means: "Update the row if it exists, Insert it if it's new"
      await Supabase.instance.client.from('user_settings').upsert({
        'user_id': userId,
        'flash_enabled': _flashEnabled,
        'vibration_enabled': _vibrationEnabled,
        'target_sounds': _selectedSounds,
        'updated_at': DateTime.now().toIso8601String(),
      });

      if (mounted) {
        // Tell the ML engine to refresh its brain with the new list
        await Provider.of<AudioMLEngine>(context, listen: false).syncSettings();

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Settings Saved!'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context); // Go back to Home Screen
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to save: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: const Color(0xFF2B95E0),
        title: const Text('Settings'),
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Text(
                  'Alert Preferences',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2B95E0),
                  ),
                ),
                const SizedBox(height: 10),

                // Flash Toggle
                SwitchListTile(
                  title: const Text('Flash Notification'),
                  subtitle: const Text('Flashes the camera LED on alert'),
                  value: _flashEnabled,
                  activeColor: const Color(0xFF2B95E0),
                  onChanged: (val) => setState(() => _flashEnabled = val),
                ),

                // Vibration Dropdown
                SwitchListTile(
                  title: const Text('Vibration Notification'),
                  subtitle: const Text('Vibrates the phone on alert'),
                  value: _vibrationEnabled,
                  activeColor: const Color(0xFF2B95E0),
                  onChanged: (val) => setState(() => _vibrationEnabled = val),
                ),

                const Divider(height: 40, thickness: 1),

                const Text(
                  'Active Sounds',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2B95E0),
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Select which sounds will trigger an alert.',
                  style: TextStyle(color: Colors.grey),
                ),
                const SizedBox(height: 10),

                // Generates checkboxes for every available sound
                ..._availableSounds.map((sound) {
                  return CheckboxListTile(
                    title: Text(sound),
                    activeColor: const Color(0xFF2B95E0),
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
                  );
                }).toList(),

                const SizedBox(height: 40),

                // Save Button
                SizedBox(
                  height: 50,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2B95E0),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(25),
                      ),
                    ),
                    onPressed: _saveSettings,
                    child: const Text(
                      'Save Settings',
                      style: TextStyle(fontSize: 18, color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
