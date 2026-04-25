import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/audio_ml_engine.dart';
import '../screens/auth/login_screen.dart';
import '../widget/bottom_nav.dart';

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
    'Baby cry',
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

  Future<void> _loadCurrentSettings() async {
    setState(() => _isLoading = true);

    final mlEngine = Provider.of<AudioMLEngine>(context, listen: false);

    await mlEngine.syncSettings();

    if (mounted) {
      setState(() {
        _selectedSounds = List.from(mlEngine.targetLabels);
        _vibrationEnabled = mlEngine.isVibrationEnabled;
        _flashEnabled = mlEngine.isFlashEnabled;
        _isLoading = false;
      });
    }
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
            backgroundColor: Color(0xFF2B95E0),
            behavior: SnackBarBehavior.floating,
          ),
        );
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

  Future<void> _signOut() async {
    try {
      await Supabase.instance.client.auth.signOut();

      if (mounted) {
        Provider.of<AudioMLEngine>(context, listen: false).stopListening();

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

  // ------------------------------------------------------------------------
  // Delete History Logic
  // ------------------------------------------------------------------------
  Future<void> _deleteHistory(String timeRange) async {
    setState(() => _isLoading = true);

    try {
      final userId = Supabase.instance.client.auth.currentUser?.id;
      if (userId == null) throw Exception("Not logged in");

      DateTime now = DateTime.now();
      DateTime today = DateTime(now.year, now.month, now.day);
      DateTime yesterday = today.subtract(const Duration(days: 1));
      DateTime last7Days = now.subtract(const Duration(days: 7));

      var query = Supabase.instance.client
          .from('alerts')
          .delete()
          .eq('user_id', userId);

      if (timeRange == 'Today') {
        query = query.gte('created_at', today.toIso8601String());
      } else if (timeRange == 'Yesterday') {
        query = query
            .gte('created_at', yesterday.toIso8601String())
            .lt('created_at', today.toIso8601String());
      } else if (timeRange == 'Last 7 Days') {
        query = query.gte('created_at', last7Days.toIso8601String());
      }

      await query;

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('History for $timeRange deleted.'),
            backgroundColor: const Color(0xFF2B95E0),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to delete history: $e'),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showDeleteDialog() {
    String selectedRange = 'All Time';
    final List<String> ranges = [
      'Today',
      'Yesterday',
      'Last 7 Days',
      'All Time',
    ];

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: const Text(
                'Clear History',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF2C3E50),
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Select the timeframe you want to delete. This cannot be undone.',
                    style: TextStyle(color: Colors.grey, fontSize: 13),
                  ),
                  const SizedBox(height: 15),
                  ...ranges.map((range) {
                    return RadioListTile<String>(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        range,
                        style: TextStyle(
                          color: selectedRange == range
                              ? const Color(0xFF2B95E0)
                              : const Color(0xFF2C3E50),
                          fontWeight: selectedRange == range
                              ? FontWeight.bold
                              : FontWeight.normal,
                        ),
                      ),
                      value: range,
                      groupValue: selectedRange,
                      activeColor: const Color(0xFF2B95E0),
                      onChanged: (value) {
                        if (value != null)
                          setDialogState(() => selectedRange = value);
                      },
                    );
                  }).toList(),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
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
                  ),
                  onPressed: () {
                    Navigator.pop(context);
                    _deleteHistory(selectedRange);
                  },
                  child: const Text(
                    'Delete',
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
      },
    );
  }

  // ------------------------------------------------------------------------
  // ADDED: Delete Account Logic & Dialog
  // ------------------------------------------------------------------------
  Future<void> _deleteAccount() async {
    setState(() => _isLoading = true);

    try {
      // Calls the secure SQL function we created in Step 1
      await Supabase.instance.client.rpc('delete_user');

      // If successful, log them out and destroy local data
      await Supabase.instance.client.auth.signOut();
      if (mounted) {
        Provider.of<AudioMLEngine>(context, listen: false).stopListening();
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) => const LoginScreen()),
          (route) => false,
        );
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Account permanently deleted.'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to delete account: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showDeleteAccountDialog() {
    TextEditingController confirmController = TextEditingController();

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            bool isConfirmed = confirmController.text == 'DELETE';

            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: const Row(
                children: [
                  Icon(Icons.warning_amber_rounded, color: Colors.redAccent),
                  SizedBox(width: 10),
                  Text(
                    'Delete Account',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.redAccent,
                    ),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'This action is permanent and cannot be undone. All your settings and history will be lost.',
                    style: TextStyle(color: Colors.grey, fontSize: 13),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Type DELETE to confirm:',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF2C3E50),
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: confirmController,
                    onChanged: (value) =>
                        setDialogState(() {}), // Updates UI as they type
                    cursorColor: Colors.redAccent,
                    decoration: InputDecoration(
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(
                          color: Colors.redAccent,
                          width: 2,
                        ),
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: Colors.grey),
                      ),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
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
                    backgroundColor: isConfirmed
                        ? Colors.redAccent
                        : Colors.grey.shade300,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: isConfirmed
                      ? () {
                          Navigator.pop(context);
                          _deleteAccount();
                        }
                      : null,
                  child: const Text(
                    'Permanently Delete',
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
      },
    );
  }
  // ------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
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
                        activeColor: const Color(0xFF2B95E0),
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
                        activeColor: const Color(0xFF2B95E0),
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
                            activeColor: const Color(0xFF2B95E0),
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

                const SizedBox(height: 35),
                _buildSectionTitle('DATA MANAGEMENT'),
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
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 5,
                    ),
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.redAccent.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.delete_outline_rounded,
                        color: Colors.redAccent,
                      ),
                    ),
                    title: const Text(
                      'Clear Alert History',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Colors.redAccent,
                      ),
                    ),
                    subtitle: const Text(
                      'Remove stored sound alerts',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    trailing: const Icon(
                      Icons.chevron_right_rounded,
                      color: Colors.grey,
                    ),
                    onTap: _showDeleteDialog,
                  ),
                ),

                const SizedBox(height: 40),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2B95E0),
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                    elevation: 5,
                    shadowColor: const Color(0xFF2B95E0).withOpacity(0.5),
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

                const SizedBox(height: 30),

                // ADDED: DANGER ZONE
                _buildSectionTitle('DANGER ZONE'),
                const SizedBox(height: 10),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: Colors.redAccent.withOpacity(0.3),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.redAccent.withOpacity(0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 5,
                        ),
                        leading: const Icon(
                          Icons.warning_amber_rounded,
                          color: Colors.redAccent,
                        ),
                        title: const Text(
                          'Delete Account',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.redAccent,
                          ),
                        ),
                        subtitle: const Text(
                          'Permanently erase your data',
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                        onTap:
                            _showDeleteAccountDialog, // Triggers the secure confirmation!
                      ),
                      Divider(
                        height: 1,
                        color: Colors.grey.shade200,
                        indent: 20,
                        endIndent: 20,
                      ),
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 5,
                        ),
                        leading: const Icon(
                          Icons.logout_rounded,
                          color: Colors.grey,
                        ),
                        title: const Text(
                          'Sign Out',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: Colors.grey,
                          ),
                        ),
                        onTap: _signOut,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 40),
              ],
            ),
      bottomNavigationBar: const CustomBottomNav(currentIndex: 2),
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
          color: title == 'DANGER ZONE'
              ? Colors.redAccent
              : Colors.grey.shade600,
          letterSpacing: 1.5,
        ),
      ),
    );
  }
}
