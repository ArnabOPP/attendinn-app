import 'dart:convert';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // For Haptic Feedback
import 'package:flutter_animate/flutter_animate.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:intl/intl.dart'; 
import '../services/auth_service.dart';
import '../services/notification_service.dart';
import 'ai_study_helper_screen.dart';
import 'notices_list_screen.dart';
import 'notice_detail_screen.dart';
import 'assignments_list_screen.dart';
import 'assignment_detail_screen.dart';
import 'login_screen.dart';

class StudentHomePage extends StatefulWidget {
  const StudentHomePage({Key? key}) : super(key: key);

  @override
  State<StudentHomePage> createState() => _StudentHomePageState();
}

class _StudentHomePageState extends State<StudentHomePage> {
  int _selectedIndex = 0;
  final _otpController = TextEditingController();
  bool _isLoading = false;

  Timer? _statusTimer;
  List<dynamic> _notices = [];
  bool _isLoadingNotices = true;
  int? _previousNoticesCount;

  List<dynamic> _assignments = [];
  bool _isLoadingAssignments = true;
  int? _previousAssignmentsCount;

  // --- Leaderboard state ---
  List<dynamic> _leaderboard = [];
  bool _isLoadingLeaderboard = true;

  // NEW: Filter Selection State
  String _selectedScope = 'college'; // Options: 'college', 'class'
  String _selectedSubject = 'All';
  String? _selectedSection;

  // NEW: Filter Options
  final List<String> _subjects = ['All', 'Maths', 'Physics', 'CSE', 'AI-ML'];
  final List<String> _sectionsList = [
    'A1', 'A2', 'A3', 'A4', 'A5', 'A6', 'A7', 'A8', 'A9', 'A10',
    'B1', 'B2', 'B3', 'B4', 'B5', 'B6', 'B7', 'B8', 'B9', 'B10'
  ];

  Map<String, dynamic>? _activeSession;
  String? _lastActiveSessionId; // Track to show pop-up only once per session

  // NEW: Track the ID of the session just completed to prevent UI flickering back to OTP
  String? _completedSessionId;

  final String baseUrl = 'https://attendinn-backend.vercel.app/api';

  @override
  void initState() {
    super.initState();

    // Initial fetch of data
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final auth = Provider.of<AuthService>(context, listen: false);
      await auth.fetchBackendUser();

      // Default the section filter to student's own section if available
      if (auth.backendUser != null && auth.backendUser!['section'] != null) {
        _selectedSection = auth.backendUser!['section'].toString().toUpperCase();
      } else {
        _selectedSection = _sectionsList[0];
      }

      _fetchNotices(); // Fetch section-specific notices
      _fetchAssignments(); // Fetch section-specific assignments
      _fetchLeaderboard(); // Initial fetch of leaderboard
    });

    // Real-time polling: Every 10 seconds, refresh data silently in the background
    _statusTimer = Timer.periodic(const Duration(seconds: 10), (timer) {
      if (mounted) {
        Provider.of<AuthService>(context, listen: false).fetchBackendUser();
        _checkActiveSession();
        _fetchNotices(isSilent: true);
        _fetchAssignments(isSilent: true);
        if (_selectedIndex == 0 || _selectedIndex == 2) {
           _fetchLeaderboard(isSilent: true);
        }
      }
    });
  }

  @override
  void dispose() {
    _statusTimer?.cancel();
    _otpController.dispose();
    super.dispose();
  }

  // UPDATED: Fetch leaderboard data with specific query parameters and timeout
  Future<void> _fetchLeaderboard({bool isSilent = false}) async {
    if (!mounted) return;
    if (!isSilent) setState(() => _isLoadingLeaderboard = true);

    try {
      // Build parameters map for Uri construction
      final Map<String, String> queryParams = {
        'scope': _selectedScope,
        'subject': _selectedSubject,
      };

      if (_selectedScope == 'class' && _selectedSection != null) {
        queryParams['section'] = _selectedSection!;
      }

      final uri = Uri.parse('$baseUrl/leaderboard/top-students')
          .replace(queryParameters: queryParams);

      debugPrint('Fetching Leaderboard: $uri');

      final response = await http.get(uri).timeout(const Duration(seconds: 12));

      if (response.statusCode == 200 && mounted) {
        setState(() {
          _leaderboard = jsonDecode(response.body);
          _isLoadingLeaderboard = false;
        });
      } else {
        if (mounted) {
          setState(() {
            _leaderboard = [];
            _isLoadingLeaderboard = false;
          });
        }
      }
    } catch (e) {
      debugPrint('Error fetching leaderboard: $e');
      if (mounted) {
        setState(() {
          _leaderboard = [];
          if (!isSilent) _isLoadingLeaderboard = false;
        });
      }
    }
  }

  // UPDATED: Fetch notices filtered by student section
  Future<void> _fetchNotices({bool isSilent = false}) async {
    final user = Provider.of<AuthService>(context, listen: false).backendUser;
    final String? section = user?['section']?.toString().toUpperCase();

    if (section == null) {
      if (!isSilent) setState(() => _isLoadingNotices = false);
      return;
    }

    try {
      final response = await http.get(Uri.parse('$baseUrl/notices/section/$section'));
      if (response.statusCode == 200 && mounted) {
        final List<dynamic> newNotices = jsonDecode(response.body);
        if (_previousNoticesCount != null && newNotices.length > _previousNoticesCount!) {
          NotificationService().showUpdateAlert('Notice', 'A new notice was posted for your section.');
        }
        _previousNoticesCount = newNotices.length;
        setState(() => _notices = newNotices);
      }
    } catch (e) {
      debugPrint('Error fetching notices: $e');
    } finally {
      if (mounted && !isSilent) setState(() => _isLoadingNotices = false);
    }
  }

  // UPDATED: Fetch assignments filtered by student section
  Future<void> _fetchAssignments({bool isSilent = false}) async {
    final user = Provider.of<AuthService>(context, listen: false).backendUser;
    final String? section = user?['section']?.toString().toUpperCase();

    if (section == null) {
      if (!isSilent) setState(() => _isLoadingAssignments = false);
      return;
    }

    try {
      final response = await http.get(Uri.parse('$baseUrl/assignments/section/$section'));
      if (response.statusCode == 200 && mounted) {
        final List<dynamic> newAssignments = jsonDecode(response.body);
        if (_previousAssignmentsCount != null && newAssignments.length > _previousAssignmentsCount!) {
          NotificationService().showUpdateAlert('Assignment', 'A new assignment was posted for your section.');
        }
        _previousAssignmentsCount = newAssignments.length;
        setState(() => _assignments = newAssignments);
      }
    } catch (e) {
      debugPrint('Error fetching assignments: $e');
    } finally {
      if (mounted && !isSilent) setState(() => _isLoadingAssignments = false);
    }
  }

  Future<void> _checkActiveSession() async {
    final user = Provider.of<AuthService>(context, listen: false).backendUser;
    final String? section = (user?['section'] ?? user?['classSection'])?.toString().toUpperCase();

    if (section == null) return;

    try {
      final response = await http.get(Uri.parse('$baseUrl/attendance/active-session/$section'));
      if (response.statusCode == 200 && mounted) {
        final data = jsonDecode(response.body);
        if (data != null && data.isNotEmpty) {
          // FIX: If the session found is the one we JUST finished, ignore it locally
          if (data['_id'] == _completedSessionId) {
            setState(() => _activeSession = null);
          } else {
            setState(() {
              _activeSession = data;
              // If a brand new session is detected, show a pop-up and system notification
              if (_lastActiveSessionId != data['_id']) {
                _lastActiveSessionId = data['_id'];
                _showSessionPopup(data['subject'] ?? 'New Class');
                NotificationService().showAttendanceAlert(data['subject'] ?? 'New Class');
              }
            });
          }
        } else {
          setState(() {
            _activeSession = null;
            _completedSessionId = null; // Reset when session officially ends/closes on server
          });
        }
      } else {
        if (mounted) setState(() => _activeSession = null);
      }
    } catch (e) {
      debugPrint('Error checking session: $e');
    }
  }

  // Alert/Pop-up when a teacher opens a session
  void _showSessionPopup(String subject) {
    HapticFeedback.vibrate(); // Physical feedback
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('🔔 Attendance for $subject is now available!'),
        backgroundColor: const Color(0xFF6B4EE6),
        behavior: SnackBarBehavior.floating,
        action: SnackBarAction(
          label: 'GO',
          textColor: Colors.white,
          onPressed: () => setState(() => _selectedIndex = 1),
        ),
      ),
    );
  }

  Future<Position> _determinePosition() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return Future.error('Location services are disabled.');

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return Future.error('Location permissions are denied');
    }

    if (permission == LocationPermission.deniedForever) {
      return Future.error('Location permissions are permanently denied.');
    }

    return await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.best);
  }

  Future<void> _markAttendance() async {
    if (_otpController.text.length != 4 || _activeSession == null) return;
    setState(() => _isLoading = true);
    final scaffoldContext = ScaffoldMessenger.of(context);
    final String currentSessionId = _activeSession!['_id']; // Store locally to lock UI

    try {
      final position = await _determinePosition();
      final authService = Provider.of<AuthService>(context, listen: false);

      final response = await http.post(
        Uri.parse('$baseUrl/attendance/mark'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'auth0Id': authService.userProfile?.sub,
          'otp': _otpController.text,
          'latitude': position.latitude,
          'longitude': position.longitude,
          'sessionId': currentSessionId, // Linked to session to prevent duplicate day-locks
        }),
      );

      final resData = jsonDecode(response.body);

      if (response.statusCode == 200) {
        scaffoldContext.showSnackBar(
            SnackBar(
                content: Text('Attendance Marked! (Distance: ${resData['distance']}m)'),
                backgroundColor: Colors.green
            )
        );
        _otpController.clear();
        await authService.fetchBackendUser();

        setState(() {
          _completedSessionId = currentSessionId; // FIX: Lock the UI for this session instantly
          _activeSession = null;
        });
      } else {
        throw Exception(resData['error']);
      }
    } catch (e) {
      scaffoldContext.showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red)
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Widget _buildHomeTab(Map<String, dynamic>? backendUser) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // FIX: Displays Name and Roll Number together in the welcome header
          Text(
              'Welcome, ${backendUser?['name'] ?? 'Student'}! (${backendUser?['roll'] ?? 'N/A'})',
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFF3E3636))
          ).animate().fadeIn().slideX(),

          const SizedBox(height: 24),
          const Padding(
              padding: EdgeInsets.only(bottom: 16.0),
              child: Text('Academic Info', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF6B4EE6)))
          ),
          _buildDetailRow(Icons.badge, 'Roll No:', backendUser?['roll'] ?? 'N/A'),
          _buildDetailRow(Icons.dashboard, 'Section:', backendUser?['section'] ?? 'N/A'),
          _buildDetailRow(Icons.location_on, 'Campus:', backendUser?['campus'] ?? 'N/A'),

          const SizedBox(height: 24),
          const Padding(
              padding: EdgeInsets.only(bottom: 16.0),
              child: Text('Personal Details', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF6B4EE6)))
          ),
          _buildDetailRow(Icons.email, 'Email:', backendUser?['email'] ?? 'N/A'),
          _buildDetailRow(Icons.cake, 'DOB:', backendUser?['dob'] ?? 'N/A'),
          _buildDetailRow(Icons.bloodtype, 'Blood Group:', backendUser?['blood_group'] ?? 'N/A'),

          const SizedBox(height: 32),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Recent Assignments', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.grey)),
              TextButton(
                  onPressed: () => setState(() => _selectedIndex = 4),
                  child: const Text('See All', style: TextStyle(color: Color(0xFFF77F00), fontWeight: FontWeight.bold))
              )
            ],
          ),
          const SizedBox(height: 12),
          // UPDATED CARD LOGIC APPLIED TO BOTH
          _buildHorizontalList(_assignments, _isLoadingAssignments, const Color(0xFFF77F00), (item) => AssignmentDetailScreen(assignment: item)),

          const SizedBox(height: 32),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Recent Notices', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.grey)),
              TextButton(
                  onPressed: () => setState(() => _selectedIndex = 3),
                  child: const Text('See All', style: TextStyle(color: Color(0xFF6B4EE6), fontWeight: FontWeight.bold))
              )
            ],
          ),
          const SizedBox(height: 12),
          // UPDATED CARD LOGIC APPLIED TO BOTH
          _buildHorizontalList(_notices, _isLoadingNotices, const Color(0xFF6B4EE6), (item) => NoticeDetailScreen(notice: item)),
          const SizedBox(height: 100),
        ],
      ),
    );
  }

  // FULLY UPDATED: Notice/Assignment preview box with Title, Sender, Date, Content, and Attachment Status
  Widget _buildHorizontalList(List<dynamic> items, bool loading, Color color, Widget Function(dynamic) target) {
    return SizedBox(
      height: 190, // Adjusted height for more content
      child: loading
          ? const Center(child: CircularProgressIndicator())
          : items.isEmpty
          ? const Center(child: Text('Nothing here yet', style: TextStyle(color: Colors.grey)))
          : ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: items.length > 5 ? 5 : items.length,
        itemBuilder: (context, index) {
          final item = items[index];

          // Safely extract data
          final String title = item['title'] ?? 'No Title';
          final String sender = item['author']?['name'] ?? 'Faculty';
          final String content = item['description'] ?? item['content'] ?? '';
          final bool hasAttachments = (item['attachments'] != null && (item['attachments'] as List).isNotEmpty);

          // Format Date for card preview
          String dateDisplay = '';
          if (item['date'] != null) {
            try {
              DateTime dt = DateTime.parse(item['date']);
              dateDisplay = DateFormat('MMM dd').format(dt);
            } catch (_) {}
          }

          return GestureDetector(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => target(item))),
            child: Container(
              width: 280,
              margin: const EdgeInsets.only(right: 16, bottom: 8, top: 4),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withOpacity(0.06),
                        blurRadius: 12,
                        offset: const Offset(0, 4)
                    )
                  ],
                  border: Border.all(color: color.withOpacity(0.1), width: 1)
              ),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header Row: Title + Date
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 16)
                          ),
                        ),
                        Text(dateDisplay, style: TextStyle(color: Colors.grey[400], fontSize: 11)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    // Sender Info
                    Row(
                      children: [
                        Icon(Icons.person_outline, size: 12, color: Colors.grey[500]),
                        const SizedBox(width: 4),
                        Text('By $sender', style: TextStyle(color: Colors.grey[600], fontSize: 11, fontWeight: FontWeight.w500)),
                      ],
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8.0),
                      child: Divider(height: 1, thickness: 0.5),
                    ),
                    // Content Snippet
                    Expanded(
                      child: Text(content,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: Colors.grey[800], fontSize: 13, height: 1.3)
                      ),
                    ),
                    const SizedBox(height: 8),
                    // Footer: Attachment Status
                    if (hasAttachments)
                      Row(
                        children: [
                          Icon(Icons.attach_file, size: 14, color: Colors.blueGrey[400]),
                          const SizedBox(width: 4),
                          Text('Contains attachment',
                              style: TextStyle(color: Colors.blueGrey[400], fontSize: 10, fontStyle: FontStyle.italic)
                          ),
                        ],
                      )
                    else
                      const SizedBox(height: 14),
                  ]
              ),
            ),
          );
        },
      ).animate().slideX(begin: 0.5, duration: 600.ms),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12.0),
      child: Row(
        children: [
          Icon(icon, size: 22, color: Colors.grey[500]),
          const SizedBox(width: 16),
          Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Color(0xFF333333))),
          Expanded(child: Text(value, textAlign: TextAlign.right, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w400, color: Color(0xFF444444)))),
        ],
      ),
    );
  }

  Widget _buildAttendanceTab(Map<String, dynamic>? backendUser) {
    final bool atDoor = backendUser?['at_door'] == true;

    // Check if the current session has already been marked based on backend records
    final bool hasMarkedCurrentSession = backendUser?['marked_sessions']?.contains(_activeSession?['_id']) ?? false;

    // 1. RFID Entry Guard (Campus Entry)
    if (!atDoor) {
      return _buildStatusCard(
          Icons.lock_outline,
          'Hardware Locked',
          'Please scan your RFID card at the campus entrance to check-in.',
          Colors.grey
      );
    }

    // 2. Success State: Already marked for this teacher session
    if ((hasMarkedCurrentSession || _activeSession?['_id'] == _completedSessionId) && _activeSession != null) {
      return _buildStatusCard(
          Icons.check_circle_outline,
          'Attendance Marked',
          'You have successfully marked present for ${_activeSession!['subject']}.',
          const Color(0xFF52B67D)
      );
    }

    // 3. Checked-In State: Waiting for Teacher
    if (_activeSession == null) {
      return _buildStatusCard(
          Icons.door_front_door_outlined,
          'At Campus',
          'You are checked in. Waiting for your teacher to open the attendance gate...',
          const Color(0xFF6B4EE6)
      );
    }

    // 4. Action State: Session Active - OTP Input UI
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(40),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 40, offset: const Offset(0, 20))]
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                  padding: const EdgeInsets.all(20),
                  decoration: const BoxDecoration(color: Color(0xFFE8F6EF), shape: BoxShape.circle),
                  child: const Icon(Icons.security, size: 50, color: Color(0xFF52B67D))
              ),
              const SizedBox(height: 24),
              const Text('Class Active!', style: TextStyle(fontSize: 18, color: Color(0xFF52B67D), fontWeight: FontWeight.bold)),
              Text(_activeSession!['subject'] ?? 'Current Class', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Color(0xFF3E3636))),
              const SizedBox(height: 8),
              const Text('Enter the 4-digit OTP provided by the teacher.', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey, fontSize: 16)),
              const SizedBox(height: 32),
              TextField(
                controller: _otpController,
                textAlign: TextAlign.center,
                keyboardType: TextInputType.number,
                maxLength: 4,
                style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, letterSpacing: 20),
                decoration: InputDecoration(
                    counterText: '',
                    filled: true,
                    fillColor: Colors.grey[100],
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none)
                ),
              ),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                height: 60,
                child: ElevatedButton(
                  onPressed: _markAttendance,
                  style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF52B67D),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))
                  ),
                  child: const Text('SUBMIT ATTENDANCE', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                ),
              ),
              const SizedBox(height: 16),
              const Text('⚠️ You must be within 300m of the classroom.', style: TextStyle(color: Colors.redAccent, fontSize: 12, fontWeight: FontWeight.bold)),
            ],
          ),
        ),
      ).animate().scale(duration: 500.ms, curve: Curves.easeOutBack),
    );
  }

  // UPDATED: Leaderboard Tab UI with 3 Dropdown Filters
  Widget _buildLeaderboardTab() {
    return Column(
      children: [
        // --- DROPDOWN FILTER SECTION ---
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 5))]
          ),
          child: Column(
            children: [
              Row(
                children: [
                  // 1. Scope Dropdown
                  Expanded(
                    child: _buildFilterDropdown(
                      label: 'Scope',
                      value: _selectedScope,
                      items: ['college', 'class'],
                      onChanged: (val) {
                        setState(() => _selectedScope = val!);
                        _fetchLeaderboard();
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  // 2. Subject Dropdown
                  Expanded(
                    child: _buildFilterDropdown(
                      label: 'Subject',
                      value: _selectedSubject,
                      items: _subjects,
                      onChanged: (val) {
                        setState(() => _selectedSubject = val!);
                        _fetchLeaderboard();
                      },
                    ),
                  ),
                ],
              ),
              if (_selectedScope == 'class') ...[
                const SizedBox(height: 12),
                // 3. Section Dropdown (Only shows if scope is 'class')
                _buildFilterDropdown(
                  label: 'Specific Section',
                  value: _selectedSection ?? _sectionsList[0],
                  items: _sectionsList,
                  onChanged: (val) {
                    setState(() => _selectedSection = val);
                    _fetchLeaderboard();
                  },
                ),
              ],
            ],
          ),
        ),

        // --- RANKING LIST SECTION ---
        Expanded(
          child: _isLoadingLeaderboard
              ? const Center(child: CircularProgressIndicator())
              : _leaderboard.isEmpty
              ? const Center(child: Text('No rankings found for this selection.', style: TextStyle(color: Colors.grey)))
              : ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: _leaderboard.length,
            itemBuilder: (context, index) {
              final student = _leaderboard[index];
              final isTopThree = index < 3;
              final List<String> medals = ['🥇', '🥈', '🥉'];

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                elevation: isTopThree ? 4 : 1,
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: isTopThree ? const Color(0xFFF77F00) : Colors.grey[200],
                    child: Text(isTopThree ? medals[index] : '${index + 1}',
                        style: TextStyle(color: isTopThree ? Colors.white : Colors.black87)),
                  ),
                  title: Text(student['name'] ?? 'Unknown',
                      style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF3E3636))),
                  subtitle: Text('Roll: ${student['roll'] ?? "N/A"} • ${student['submissionCount'] ?? 0} Tasks • ${student['attendanceCount'] ?? 0} Presence'),
                  trailing: Text(
                    '${student['score'] ?? 0} pts',
                    style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF6B4EE6), fontSize: 16),
                  ),
                ),
              ).animate().fadeIn(delay: (index * 50).ms).slideX(begin: 0.2);
            },
          ),
        ),
      ],
    );
  }

  // Helper Widget for consistent Dropdowns
  Widget _buildFilterDropdown({required String label, required String value, required List<String> items, required Function(String?) onChanged}) {
    return DropdownButtonFormField<String>(
      value: value,
      decoration: InputDecoration(
        labelText: label,
        isDense: true,
        filled: true,
        fillColor: Colors.grey[50],
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey[300]!)),
      ),
      items: items.map((e) => DropdownMenuItem(value: e, child: Text(e, style: const TextStyle(fontSize: 14)))).toList(),
      onChanged: onChanged,
    );
  }

  Widget _buildStatusCard(IconData icon, String title, String msg, Color color) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 60, horizontal: 20),
          decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(40),
              border: Border.all(color: color.withOpacity(0.2), width: 2)
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 80, color: color),
              const SizedBox(height: 24),
              Text(title, style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: color)),
              const SizedBox(height: 12),
              Text(msg, textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey, fontSize: 16)),
            ],
          ),
        ),
      ),
    ).animate().fadeIn();
  }

  @override
  Widget build(BuildContext context) {
    final backendUser = Provider.of<AuthService>(context).backendUser;
    final List<Widget> pages = [
      _buildHomeTab(backendUser),
      _buildAttendanceTab(backendUser),
      _buildLeaderboardTab(), // Updated to function call
      NoticesListScreen(notices: _notices),
      AssignmentsListScreen(assignments: _assignments)
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      appBar: AppBar(
        title: Row(
          children: [
            Image.asset('assets/images/company_logo.png', height: 32),
            const SizedBox(width: 8),
            Text(
                ['Student Dashboard', 'Attendance', 'Leaderboard', 'Notices', 'Assignments'][_selectedIndex],
                style: const TextStyle(color: Colors.black87, fontWeight: FontWeight.bold)
            ),
          ],
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
              icon: const Icon(Icons.logout, color: Colors.black87),
              onPressed: () async {
                await Provider.of<AuthService>(context, listen: false).logout();
                if (!mounted) return;
                Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const LoginScreen()), (route) => false);
              }
          )
        ],
      ),
      body: Stack(
          children: [
            IndexedStack(
              index: _selectedIndex,
              children: pages,
            ),
            if (_isLoading)
              Container(
                  color: Colors.black.withOpacity(0.3),
                  child: const Center(child: CircularProgressIndicator(color: Color(0xFF52B67D)))
              )
          ]
      ),
      floatingActionButton: _selectedIndex == 0 ? FloatingActionButton.extended(
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StudyHelperPage())),
          backgroundColor: const Color(0xFFDCD6F7),
          icon: const Icon(Icons.auto_awesome, color: Color(0xFF6B4EE6)),
          label: const Text('Study Helper AI', style: TextStyle(color: Color(0xFF6B4EE6), fontWeight: FontWeight.bold))
      ).animate().scale(delay: 500.ms) : null,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 20, offset: const Offset(0, -5))]
        ),
        child: ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
            child: BottomNavigationBar(
                currentIndex: _selectedIndex,
                onTap: (index) {
                  setState(() => _selectedIndex = index);
                  // Refresh leaderboard when tab is selected
                  if (index == 2) _fetchLeaderboard();
                },
                backgroundColor: Colors.white,
                selectedItemColor: const Color(0xFF6B4EE6),
                unselectedItemColor: Colors.grey[400],
                showUnselectedLabels: true,
                type: BottomNavigationBarType.fixed,
                elevation: 0,
                items: const [
                  BottomNavigationBarItem(icon: Icon(Icons.home_rounded), label: 'Home'),
                  BottomNavigationBarItem(icon: Icon(Icons.how_to_reg), label: 'Attendance'),
                  BottomNavigationBarItem(icon: Icon(Icons.emoji_events), label: 'Leaderboard'),
                  BottomNavigationBarItem(icon: Icon(Icons.notifications), label: 'Notices'),
                  BottomNavigationBarItem(icon: Icon(Icons.assignment), label: 'Assignments')
                ]
            )
        ),
      ),
    );
  }
}
