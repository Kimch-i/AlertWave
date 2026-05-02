import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../widget/bottom_nav.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({Key? key}) : super(key: key);

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  // Filter States
  String _selectedSound = 'All Sounds';
  String _selectedTime = 'All Time';

  final List<String> _soundOptions = [
    'All Sounds',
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

  final List<String> _timeOptions = [
    'All Time',
    'Today',
    'Yesterday',
    'Last 7 Days',
  ];

  // Helper to format timestamps gracefully
  String _formatTime(String? timestamp) {
    if (timestamp == null) return "Just now";
    try {
      DateTime dt = DateTime.parse(timestamp).toLocal();
      int hour = dt.hour;
      String period = hour >= 12 ? 'PM' : 'AM';
      if (hour > 12) hour -= 12;
      if (hour == 0) hour = 12;
      String minute = dt.minute.toString().padLeft(2, '0');
      return '${dt.month}/${dt.day}/${dt.year} • $hour:$minute $period';
    } catch (e) {
      return "Recently";
    }
  }

  // Smart Icon generator based on the sound name
  IconData _getIconForSound(String soundName) {
    final name = soundName.toLowerCase();
    if (name.contains('car')) return Icons.directions_car_rounded;
    if (name.contains('clap')) return Icons.sign_language_rounded;
    if (name.contains('speech') || name.contains('voice'))
      return Icons.record_voice_over_rounded;
    if (name.contains('wind')) return Icons.air_rounded;
    if (name.contains('explosion') || name.contains('crash'))
      return Icons.local_fire_department_rounded;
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

  @override
  Widget build(BuildContext context) {
    final alertStream = Supabase.instance.client
        .from('alerts')
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: false);

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA), // Premium off-white background
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        automaticallyImplyLeading: false, // Removes the default back button
        title: const Text(
          'Alert History',
          style: TextStyle(
            color: Color(0xFF2C3E50),
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: Column(
        children: [
          // -----------------------------------------
          // FILTER SECTION
          // -----------------------------------------
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: _buildDropdown(
                    value: _selectedSound,
                    items: _soundOptions,
                    icon: Icons.filter_list_rounded,
                    onChanged: (val) {
                      if (val != null) setState(() => _selectedSound = val);
                    },
                  ),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: _buildDropdown(
                    value: _selectedTime,
                    items: _timeOptions,
                    icon: Icons.calendar_today_rounded,
                    onChanged: (val) {
                      if (val != null) setState(() => _selectedTime = val);
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // -----------------------------------------
          // HISTORY LIST SECTION
          // -----------------------------------------
          Expanded(
            child: StreamBuilder<List<Map<String, dynamic>>>(
              stream: alertStream,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(color: Color(0xFF2B95E0)),
                  );
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      'Error: ${snapshot.error}',
                      style: const TextStyle(color: Colors.redAccent),
                    ),
                  );
                }

                List<Map<String, dynamic>> rawAlerts = snapshot.data ?? [];

                // Apply Filters
                List<Map<String, dynamic>> filteredAlerts = rawAlerts.where((
                  alert,
                ) {
                  String dbSound = alert['sound_type'] ?? '';

                  if (_selectedSound != 'All Sounds') {
                    if (_selectedSound == 'Baby cry') {
                      // Allow both the old and new string to pass the filter
                      if (dbSound != 'Baby cry' &&
                          dbSound != 'Baby cry, infant cry')
                        return false;
                    } else if (dbSound != _selectedSound) {
                      return false;
                    }
                  }

                  if (_selectedTime != 'All Time') {
                    DateTime alertDate = DateTime.parse(
                      alert['created_at'],
                    ).toLocal();
                    DateTime now = DateTime.now();
                    DateTime today = DateTime(now.year, now.month, now.day);
                    DateTime yesterday = today.subtract(
                      const Duration(days: 1),
                    );

                    if (_selectedTime == 'Today') {
                      if (alertDate.isBefore(today)) return false;
                    } else if (_selectedTime == 'Yesterday') {
                      if (alertDate.isBefore(yesterday) ||
                          alertDate.isAfter(
                            today.subtract(const Duration(milliseconds: 1)),
                          )) {
                        return false;
                      }
                    } else if (_selectedTime == 'Last 7 Days') {
                      if (alertDate.isBefore(
                        now.subtract(const Duration(days: 7)),
                      )) {
                        return false;
                      }
                    }
                  }
                  return true;
                }).toList();

                if (filteredAlerts.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.history_rounded,
                          size: 80,
                          color: Colors.grey.shade300,
                        ),
                        const SizedBox(height: 20),
                        Text(
                          rawAlerts.isEmpty
                              ? "No alerts recorded yet."
                              : "No alerts match your filters.",
                          style: const TextStyle(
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
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: filteredAlerts.length,
                  itemBuilder: (context, index) {
                    final alertData = filteredAlerts[index];
                    String soundName =
                        alertData['sound_type'] ?? 'Unknown Sound';
                    if (soundName == 'Baby cry, infant cry') {
                      soundName = 'Baby cry';
                    }
                    final proximity = alertData['proximity'] ?? 'Unknown';
                    final timeString = _formatTime(alertData['created_at']);

                    bool isClose = proximity == 'Very Close';

                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(16),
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
                          const SizedBox(width: 15),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  soundName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                    color: Color(0xFF2C3E50),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  timeString,
                                  style: TextStyle(
                                    color: Colors.grey.shade500,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (proximity != 'Unknown' && proximity.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    (isClose ? Colors.redAccent : Colors.grey)
                                        .withOpacity(0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                proximity,
                                style: TextStyle(
                                  color: isClose
                                      ? Colors.redAccent
                                      : Colors.grey.shade600,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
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
      bottomNavigationBar: const CustomBottomNav(currentIndex: 1),
    );
  }

  Widget _buildDropdown({
    required String value,
    required List<String> items,
    required IconData icon,
    required Function(String?) onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isExpanded: true,
          // Upgraded the arrow icon to look softer
          icon: Icon(
            Icons.keyboard_arrow_down_rounded,
            color: Colors.grey.shade500,
          ),

          // ----------------------------------------------------
          // New styling for the opened pop-up menu!
          // ----------------------------------------------------
          dropdownColor: Colors.white,
          borderRadius: BorderRadius.circular(
            20,
          ), // Rounds the pop-up menu corners
          elevation: 8, // Adds a soft floating shadow to the menu
          menuMaxHeight:
              300, // Prevents the menu from taking up the whole screen
          // ----------------------------------------------------
          items: items.map((item) {
            bool isSelected = item == value;

            return DropdownMenuItem(
              value: item,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    // Shows the icon if selected, otherwise keeps empty space for perfect alignment
                    if (isSelected)
                      Icon(icon, size: 18, color: const Color(0xFF2B95E0))
                    else
                      const SizedBox(width: 18),

                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        item,
                        style: TextStyle(
                          fontSize: 14,
                          // Changes color and weight if it is the currently selected item
                          fontWeight: isSelected
                              ? FontWeight.bold
                              : FontWeight.w500,
                          color: isSelected
                              ? const Color(0xFF2B95E0)
                              : const Color(0xFF2C3E50),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }
}
