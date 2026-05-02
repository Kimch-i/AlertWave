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

  // Emergency Email Controller
  final TextEditingController _emergencyEmailCtrl = TextEditingController();

  final List<String> _availableSounds = [
    'Baby cry',
    'Car horn',
    'Knock',
    'Clapping',
    'Speech',
    'Bang',
    'Crash/Smash',
    'Breaking Glass',
    'Bicycle Bell',
    'Emergency Siren',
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

    // Fetch the emergency email directly from Supabase
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId != null) {
      final data = await Supabase.instance.client
          .from('user_settings')
          .select('emergency_email')
          .eq('user_id', userId)
          .maybeSingle();
      if (data != null && data['emergency_email'] != null) {
        _emergencyEmailCtrl.text = data['emergency_email'];
      }
    }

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
        'emergency_email': _emergencyEmailCtrl.text.trim(),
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
  // ACCOUNT SETTINGS LOGIC
  // ------------------------------------------------------------------------

  // 1. Edit Profile (Username & Email only)
  void _showEditProfileSheet() {
    final user = Supabase.instance.client.auth.currentUser;
    final usernameCtrl = TextEditingController(
      text: user?.userMetadata?['username'] ?? '',
    );
    final emailCtrl = TextEditingController(text: user?.email ?? '');
    bool isSaving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 30,
                right: 30,
                top: 30,
                bottom: MediaQuery.of(context).viewInsets.bottom + 30,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Edit Profile',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF2C3E50),
                    ),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'Update your personal account details.',
                    style: TextStyle(color: Colors.grey, fontSize: 14),
                  ),
                  const SizedBox(height: 25),

                  TextField(
                    controller: usernameCtrl,
                    cursorColor: const Color(0xFF2B95E0),
                    decoration: InputDecoration(
                      labelText: 'Username',
                      prefixIcon: const Icon(
                        Icons.person_outline,
                        color: Colors.grey,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(
                          color: Color(0xFF2B95E0),
                          width: 2,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 15),

                  TextField(
                    controller: emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    cursorColor: const Color(0xFF2B95E0),
                    decoration: InputDecoration(
                      labelText: 'Email Address',
                      prefixIcon: const Icon(
                        Icons.email_outlined,
                        color: Colors.grey,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(
                          color: Color(0xFF2B95E0),
                          width: 2,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 30),

                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2B95E0),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(25),
                        ),
                      ),
                      onPressed: isSaving
                          ? null
                          : () async {
                              setSheetState(() => isSaving = true);
                              try {
                                await Supabase.instance.client.auth.updateUser(
                                  UserAttributes(
                                    email: emailCtrl.text.trim().isNotEmpty
                                        ? emailCtrl.text.trim()
                                        : null,
                                    data: {
                                      'username': usernameCtrl.text.trim(),
                                    },
                                  ),
                                );
                                if (mounted) {
                                  Navigator.pop(context);
                                  // FIXED: Now uses brand blue
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Profile updated!'),
                                      backgroundColor: Color(0xFF2B95E0),
                                    ),
                                  );
                                }
                              } on AuthException catch (e) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(e.message),
                                    backgroundColor: Colors.redAccent,
                                  ),
                                );
                              } finally {
                                if (mounted)
                                  setSheetState(() => isSaving = false);
                              }
                            },
                      child: isSaving
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Text(
                              'Save Changes',
                              style: TextStyle(
                                fontSize: 16,
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // 2. Change Password (Secure OTP Flow)
  void _showChangePasswordSheet() {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null || user.email == null) return;

    final otpCtrl = TextEditingController();
    final passwordCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();

    bool isSaving = false;
    bool otpSent = false;
    bool obscurePassword = true;
    bool obscureConfirm = true;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 30,
                right: 30,
                top: 30,
                bottom: MediaQuery.of(context).viewInsets.bottom + 30,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Change Password',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF2C3E50),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    otpSent
                        ? 'Enter the 8-digit OTP sent to your email to confirm the change.'
                        : 'For your security, we will send a verification code to your email before changing your password.',
                    style: const TextStyle(color: Colors.grey, fontSize: 14),
                  ),
                  const SizedBox(height: 25),

                  // STATE 1: Need to send OTP
                  if (!otpSent) ...[
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2B95E0),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(25),
                          ),
                        ),
                        onPressed: isSaving
                            ? null
                            : () async {
                                setSheetState(() => isSaving = true);
                                try {
                                  await Supabase.instance.client.auth
                                      .resetPasswordForEmail(user.email!);
                                  setSheetState(() => otpSent = true);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'OTP sent! Check your email.',
                                      ),
                                      backgroundColor: Color(0xFF2B95E0),
                                    ),
                                  );
                                } catch (e) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(e.toString()),
                                      backgroundColor: Colors.redAccent,
                                    ),
                                  );
                                } finally {
                                  if (mounted)
                                    setSheetState(() => isSaving = false);
                                }
                              },
                        child: isSaving
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text(
                                'Send OTP',
                                style: TextStyle(
                                  fontSize: 16,
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                      ),
                    ),
                  ]
                  // STATE 2: Enter OTP and New Password
                  else ...[
                    TextField(
                      controller: otpCtrl,
                      keyboardType: TextInputType.number,
                      maxLength: 8,
                      cursorColor: const Color(0xFF2B95E0),
                      decoration: InputDecoration(
                        labelText: '8-Digit OTP',
                        prefixIcon: const Icon(
                          Icons.pin_outlined,
                          color: Colors.grey,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(
                            color: Color(0xFF2B95E0),
                            width: 2,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 15),
                    TextField(
                      controller: passwordCtrl,
                      obscureText: obscurePassword,
                      cursorColor: const Color(0xFF2B95E0),
                      decoration: InputDecoration(
                        labelText: 'New Password',
                        prefixIcon: const Icon(
                          Icons.lock_outline,
                          color: Colors.grey,
                        ),
                        suffixIcon: IconButton(
                          icon: Icon(
                            obscurePassword
                                ? Icons.visibility_off
                                : Icons.visibility,
                            color: Colors.grey,
                          ),
                          onPressed: () => setSheetState(
                            () => obscurePassword = !obscurePassword,
                          ),
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(
                            color: Color(0xFF2B95E0),
                            width: 2,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 15),
                    TextField(
                      controller: confirmCtrl,
                      obscureText: obscureConfirm,
                      cursorColor: const Color(0xFF2B95E0),
                      decoration: InputDecoration(
                        labelText: 'Confirm New Password',
                        prefixIcon: const Icon(
                          Icons.lock_reset,
                          color: Colors.grey,
                        ),
                        suffixIcon: IconButton(
                          icon: Icon(
                            obscureConfirm
                                ? Icons.visibility_off
                                : Icons.visibility,
                            color: Colors.grey,
                          ),
                          onPressed: () => setSheetState(
                            () => obscureConfirm = !obscureConfirm,
                          ),
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(
                            color: Color(0xFF2B95E0),
                            width: 2,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 30),

                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        // FIXED: Now uses brand blue instead of green
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2B95E0),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(25),
                          ),
                        ),
                        onPressed: isSaving
                            ? null
                            : () async {
                                if (passwordCtrl.text.isEmpty ||
                                    confirmCtrl.text.isEmpty ||
                                    otpCtrl.text.isEmpty) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Please fill all fields'),
                                      backgroundColor: Colors.redAccent,
                                    ),
                                  );
                                  return;
                                }
                                if (passwordCtrl.text != confirmCtrl.text) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Passwords do not match!'),
                                      backgroundColor: Colors.redAccent,
                                    ),
                                  );
                                  return;
                                }

                                setSheetState(() => isSaving = true);
                                try {
                                  // Verify the OTP first
                                  await Supabase.instance.client.auth.verifyOTP(
                                    email: user.email!,
                                    token: otpCtrl.text.trim(),
                                    type: OtpType.recovery,
                                  );
                                  // Then update the password securely
                                  await Supabase.instance.client.auth
                                      .updateUser(
                                        UserAttributes(
                                          password: passwordCtrl.text.trim(),
                                        ),
                                      );

                                  if (mounted) {
                                    Navigator.pop(context);
                                    // FIXED: Now uses brand blue
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Password successfully changed!',
                                        ),
                                        backgroundColor: Color(0xFF2B95E0),
                                      ),
                                    );
                                  }
                                } on AuthException catch (e) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(e.message),
                                      backgroundColor: Colors.redAccent,
                                    ),
                                  );
                                } finally {
                                  if (mounted)
                                    setSheetState(() => isSaving = false);
                                }
                              },
                        child: isSaving
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text(
                                'Verify & Update Password',
                                style: TextStyle(
                                  fontSize: 16,
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }

  // ------------------------------------------------------------------------
  // LEGAL & INFO DIALOGS
  // ------------------------------------------------------------------------
  void _showTermsDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Terms & Privacy Policy',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Color(0xFF2C3E50),
            ),
          ),
          content: const SingleChildScrollView(
            child: Text(
              "Welcome to AlertWave!\n\n"
              "1. Audio Processing & Privacy\n"
              "AlertWave uses your device's microphone to listen for environmental sounds. Your audio data is processed locally on your device in real-time. We DO NOT record, store, or transmit your raw audio files to our servers.\n\n"
              "2. Data Collection\n"
              "We only store the data necessary for your account to function: your email address, username, settings preferences, and a text log of your alert history (e.g., 'Car horn at 2:00 PM').\n\n"
              "3. Hardware Alerts\n"
              "This app uses your device's vibration motor and camera flash. Prolonged use of the camera flash may cause your device to heat up or drain battery quickly.\n\n"
              "4. User Control\n"
              "You maintain full control over your data. You may clear your alert history or permanently delete your account and all associated data at any time from the Preferences menu.",
              style: TextStyle(
                fontSize: 14,
                color: Colors.black87,
                height: 1.5,
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text(
                'Close',
                style: TextStyle(
                  color: Color(0xFF2B95E0),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showAboutDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Row(
            children: [
              Icon(Icons.waves_rounded, color: Color(0xFF2B95E0)),
              SizedBox(width: 10),
              Text(
                'About AlertWave',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF2C3E50),
                ),
              ),
            ],
          ),
          content: const Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Version 1.0.0",
                style: TextStyle(
                  color: Colors.grey,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 15),
              Text(
                "AlertWave is an AI-powered accessibility and safety application designed to detect critical environmental sounds and provide immediate physical and visual feedback to the user.",
                style: TextStyle(fontSize: 14, height: 1.5),
              ),
              SizedBox(height: 20),
              Text(
                "Powered by TensorFlow Lite & Supabase",
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text(
                'Close',
                style: TextStyle(
                  color: Color(0xFF2B95E0),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // ------------------------------------------------------------------------
  // Delete History & Account Logic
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

  Future<void> _deleteAccount() async {
    setState(() => _isLoading = true);
    try {
      await Supabase.instance.client.rpc('delete_user');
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
                    onChanged: (value) => setDialogState(() {}),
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
                // ------------------------------------------------------------------------
                // ACCOUNT MANAGEMENT SECTION
                // ------------------------------------------------------------------------
                _buildSectionTitle('ACCOUNT MANAGEMENT'),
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
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 5,
                        ),
                        leading: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF2B95E0).withOpacity(0.1),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.person_outline_rounded,
                            color: Color(0xFF2B95E0),
                          ),
                        ),
                        title: const Text(
                          'Edit Profile',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF2C3E50),
                          ),
                        ),
                        subtitle: const Text(
                          'Update username and email',
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                        trailing: const Icon(
                          Icons.chevron_right_rounded,
                          color: Colors.grey,
                        ),
                        onTap: _showEditProfileSheet,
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
                        leading: Container(
                          padding: const EdgeInsets.all(8),
                          // FIXED: Now uses brand blue
                          decoration: BoxDecoration(
                            color: const Color(0xFF2B95E0).withOpacity(0.1),
                            shape: BoxShape.circle,
                          ),
                          // FIXED: Now uses brand blue
                          child: const Icon(
                            Icons.lock_reset_rounded,
                            color: Color(0xFF2B95E0),
                          ),
                        ),
                        title: const Text(
                          'Change Password',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF2C3E50),
                          ),
                        ),
                        subtitle: const Text(
                          'Secure OTP update',
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                        trailing: const Icon(
                          Icons.chevron_right_rounded,
                          color: Colors.grey,
                        ),
                        onTap: _showChangePasswordSheet,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 35),

                // ------------------------------------------------------------------------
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

                const SizedBox(height: 35),
                // ------------------------------------------------------------------------
                // EMERGENCY CONTACT SECTION
                // ------------------------------------------------------------------------
                _buildSectionTitle('EMERGENCY CONTACT (SOS)'),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(20),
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
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Helper Email',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF2C3E50),
                        ),
                      ),
                      const SizedBox(height: 5),
                      const Text(
                        'This person will receive your location and sound logs when you trigger an SOS.',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                      const SizedBox(height: 15),
                      TextField(
                        controller: _emergencyEmailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        cursorColor: const Color(0xFF2B95E0),
                        decoration: InputDecoration(
                          hintText: 'e.g., family@example.com',
                          prefixIcon: const Icon(
                            Icons.medical_services_outlined,
                            color: Colors.redAccent,
                          ),
                          filled: true,
                          fillColor: const Color(0xFFF5F7FA),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide.none,
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(
                              color: Color(0xFF2B95E0),
                              width: 1,
                            ),
                          ),
                        ),
                      ),
                    ],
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

                const SizedBox(height: 35),

                // ------------------------------------------------------------------------
                // LEGAL & INFO SECTION
                // ------------------------------------------------------------------------
                _buildSectionTitle('LEGAL & INFO'),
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
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 5,
                        ),
                        leading: const Icon(
                          Icons.description_outlined,
                          color: Colors.grey,
                        ),
                        title: const Text(
                          'Terms & Privacy Policy',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF2C3E50),
                          ),
                        ),
                        trailing: const Icon(
                          Icons.chevron_right_rounded,
                          color: Colors.grey,
                        ),
                        onTap: _showTermsDialog,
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
                          Icons.info_outline_rounded,
                          color: Colors.grey,
                        ),
                        title: const Text(
                          'About AlertWave',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF2C3E50),
                          ),
                        ),
                        trailing: const Icon(
                          Icons.chevron_right_rounded,
                          color: Colors.grey,
                        ),
                        onTap: _showAboutDialog,
                      ),
                    ],
                  ),
                ),

                // ------------------------------------------------------------------------
                const SizedBox(height: 35),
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
                        onTap: _showDeleteAccountDialog,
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
