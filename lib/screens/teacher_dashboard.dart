import 'dart:convert';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/auth_service.dart';
import 'login_screen.dart';
import 'notices_list_screen.dart';
import 'assignments_list_screen.dart';

class TeacherHomePage extends StatefulWidget {
  const TeacherHomePage({Key? key}) : super(key: key);

  @override
  State<TeacherHomePage> createState() => _TeacherHomePageState();
}

class _TeacherHomePageState extends State<TeacherHomePage> {
  int _selectedIndex = 0;
  bool _isLoading = false;

  final List<String> _sections = ['A1', 'A2', 'A3', 'A4', 'A5', 'A6', 'A7', 'A8', 'A9', 'A10', 'B1', 'B2', 'B3', 'B4', 'B5', 'B6', 'B7', 'B8', 'B9', 'B10'];
  final String baseUrl = 'https://attendinn-backend.vercel.app/api';

  String? _selectedSection;
  String? _currentOtp;
  final _subjectController = TextEditingController();
  Map<String, List<dynamic>> _stats = {'marked': [], 'scanned': [], 'absent': []};
  Timer? _statsTimer;
  Timer? _backgroundTimer;

  final _noticeTitleController = TextEditingController();
  final _noticeContentController = TextEditingController();
  final _noticeLinkController = TextEditingController();
  List<PlatformFile> _noticeFiles = [];
  List<dynamic> _pastNotices = [];
  bool _isLoadingPastNotices = false;
  List<String> _noticeVisibleTo = [];
  String? _editingNoticeId;

  final _assignmentTitleController = TextEditingController();
  final _assignmentDescController = TextEditingController();
  DateTime? _assignmentDeadline;
  List<PlatformFile> _assignmentFiles = [];
  List<dynamic> _pastAssignments = [];
  bool _isLoadingPastAssignments = false;
  List<String> _assignmentVisibleTo = [];
  String? _editingAssignmentId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final backendUser = Provider.of<AuthService>(context, listen: false).backendUser;
      if (backendUser != null && backendUser['section'] != null) {
        _subjectController.text = backendUser['section'];
      }
      Provider.of<AuthService>(context, listen: false).fetchBackendUser();
      _fetchPastNotices();
      _fetchPastAssignments();
    });

    _backgroundTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted) {
        _fetchPastNotices(isSilent: true);
        _fetchPastAssignments(isSilent: true);
      }
    });
  }

  @override
  void dispose() {
    _statsTimer?.cancel();
    _backgroundTimer?.cancel();
    _subjectController.dispose();
    _noticeTitleController.dispose();
    _noticeContentController.dispose();
    _noticeLinkController.dispose();
    _assignmentTitleController.dispose();
    _assignmentDescController.dispose();
    super.dispose();
  }

  Future<void> _launchURL(String url) async {
    if (await canLaunchUrl(Uri.parse(url))) await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  Future<List<String>> _uploadFiles(List<PlatformFile> files) async {
    List<String> urls = [];
    for (var file in files) {
      if (file.path != null) {
        var request = http.MultipartRequest('POST', Uri.parse('$baseUrl/upload'));
        request.files.add(await http.MultipartFile.fromPath('file', file.path!));
        var res = await http.Response.fromStream(await request.send());
        if (res.statusCode == 200) urls.add(jsonDecode(res.body)['webViewLink']);
      }
    }
    return urls;
  }

  Future<void> _fetchPastNotices({bool isSilent = false}) async {
    final sub = Provider.of<AuthService>(context, listen: false).userProfile?.sub;
    if (sub == null) return;
    if (!isSilent) setState(() => _isLoadingPastNotices = true);
    try {
      final res = await http.get(Uri.parse('$baseUrl/notices/teacher/$sub'));
      if (res.statusCode == 200 && mounted) setState(() => _pastNotices = jsonDecode(res.body));
    } finally { if(mounted && !isSilent) setState(() => _isLoadingPastNotices = false); }
  }

  Future<void> _publishNotice() async {
    if (_noticeTitleController.text.isEmpty || _noticeContentController.text.isEmpty || _noticeVisibleTo.isEmpty) return;
    setState(() => _isLoading = true);
    try {
      final urls = await _uploadFiles(_noticeFiles);
      final body = jsonEncode({
        'auth0Id': Provider.of<AuthService>(context, listen: false).userProfile!.sub,
        'title': _noticeTitleController.text,
        'content': _noticeContentController.text,
        'links': _noticeLinkController.text.isNotEmpty ? [_noticeLinkController.text] : [],
        'attachments': urls,
        'visibleTo': _noticeVisibleTo,
      });

      http.Response res;
      if (_editingNoticeId != null) {
        res = await http.put(Uri.parse('$baseUrl/notices/$_editingNoticeId'), headers: {'Content-Type': 'application/json'}, body: body);
      } else {
        res = await http.post(Uri.parse('$baseUrl/notices'), headers: {'Content-Type': 'application/json'}, body: body);
      }

      if (res.statusCode == 200 || res.statusCode == 201) {
        _noticeTitleController.clear(); _noticeContentController.clear(); _noticeLinkController.clear();
        setState(() { _noticeFiles = []; _noticeVisibleTo = []; _editingNoticeId = null; });
        _fetchPastNotices();
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_editingNoticeId != null ? 'Notice Updated!' : 'Notice Published!'), backgroundColor: Colors.green));
      }
    } finally { if(mounted) setState(() => _isLoading = false); }
  }

  void _editNotice(dynamic notice) {
    setState(() {
      _editingNoticeId = notice['_id'];
      _noticeTitleController.text = notice['title'] ?? '';
      _noticeContentController.text = notice['content'] ?? '';
      _noticeVisibleTo = List<String>.from(notice['visibleTo'] ?? []);
      _selectedIndex = 2;
    });
  }

  Future<void> _fetchPastAssignments({bool isSilent = false}) async {
    final sub = Provider.of<AuthService>(context, listen: false).userProfile?.sub;
    if (sub == null) return;
    if (!isSilent) setState(() => _isLoadingPastAssignments = true);
    try {
      final res = await http.get(Uri.parse('$baseUrl/assignments/teacher/$sub'));
      if (res.statusCode == 200 && mounted) setState(() => _pastAssignments = jsonDecode(res.body));
    } finally { if(mounted && !isSilent) setState(() => _isLoadingPastAssignments = false); }
  }

  Future<void> _publishAssignment() async {
    if (_assignmentTitleController.text.isEmpty || _assignmentDescController.text.isEmpty || _assignmentVisibleTo.isEmpty || _assignmentDeadline == null) return;
    setState(() => _isLoading = true);
    try {
      final urls = await _uploadFiles(_assignmentFiles);
      final body = jsonEncode({
        'auth0Id': Provider.of<AuthService>(context, listen: false).userProfile!.sub,
        'title': _assignmentTitleController.text,
        'description': _assignmentDescController.text,
        'deadline': _assignmentDeadline!.toIso8601String(),
        'attachments': urls,
        'visibleTo': _assignmentVisibleTo,
      });

      http.Response res;
      if (_editingAssignmentId != null) {
        res = await http.put(Uri.parse('$baseUrl/assignments/$_editingAssignmentId'), headers: {'Content-Type': 'application/json'}, body: body);
      } else {
        res = await http.post(Uri.parse('$baseUrl/assignments'), headers: {'Content-Type': 'application/json'}, body: body);
      }

      if (res.statusCode == 200 || res.statusCode == 201) {
        _assignmentTitleController.clear(); _assignmentDescController.clear();
        setState(() { _assignmentFiles = []; _assignmentVisibleTo = []; _assignmentDeadline = null; _editingAssignmentId = null; });
        _fetchPastAssignments();
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_editingAssignmentId != null ? 'Assignment Updated!' : 'Assignment Created!'), backgroundColor: Colors.green));
      }
    } finally { if(mounted) setState(() => _isLoading = false); }
  }

  void _editAssignment(dynamic assignment) {
    setState(() {
      _editingAssignmentId = assignment['_id'];
      _assignmentTitleController.text = assignment['title'] ?? '';
      _assignmentDescController.text = assignment['description'] ?? '';
      _assignmentDeadline = assignment['deadline'] != null ? DateTime.parse(assignment['deadline']) : null;
      _assignmentVisibleTo = List<String>.from(assignment['visibleTo'] ?? []);
      _selectedIndex = 3;
    });
  }

  void _showSubmissions(dynamic assignment) {
    showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(25))),
        builder: (context) {
          final submissions = assignment['submissions'] as List? ?? [];
          return DraggableScrollableSheet(
            initialChildSize: 0.6,
            maxChildSize: 0.9,
            minChildSize: 0.4,
            expand: false,
            builder: (_, controller) => Container(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Text('Submissions for ${assignment['title']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),
                  Expanded(
                    child: submissions.isEmpty
                        ? const Center(child: Text('No submissions yet.', style: TextStyle(color: Colors.grey)))
                        : ListView.builder(
                        controller: controller,
                        itemCount: submissions.length,
                        itemBuilder: (context, i) {
                          final sub = submissions[i];
                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            child: ListTile(
                              title: Text(sub['student']['name'] ?? 'Student'),
                              subtitle: Text(sub['textContent'] ?? 'No text response'),
                              trailing: sub['fileUrl'] != null
                                  ? IconButton(icon: const Icon(Icons.download, color: Colors.blue), onPressed: () => _launchURL(sub['fileUrl']))
                                  : null,
                            ),
                          );
                        }
                    ),
                  ),
                ],
              ),
            ),
          );
        }
    );
  }

  Future<void> _fetchStats() async {
    if (_selectedSection == null) return;
    try {
      final res = await http.get(Uri.parse('$baseUrl/attendance/stats/$_selectedSection'));
      if (res.statusCode == 200 && mounted) {
        final data = jsonDecode(res.body);
        setState(() => _stats = {'marked': List.from(data['marked'] ?? []), 'scanned': List.from(data['scanned'] ?? []), 'absent': List.from(data['absent'] ?? [])});
      }
    } catch (e) { debugPrint('$e'); }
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

  Future<void> _startAttendanceSession() async {
    if (_selectedSection == null) return;
    setState(() => _isLoading = true);
    try {
      final pos = await _determinePosition();
      final res = await http.post(Uri.parse('$baseUrl/attendance/start-session'), headers: {'Content-Type': 'application/json'}, body: jsonEncode({
        'auth0Id': Provider.of<AuthService>(context, listen: false).userProfile?.sub,
        'section': _selectedSection,
        'subject': _subjectController.text,
        'latitude': pos.latitude,
        'longitude': pos.longitude,
      }));
      if (res.statusCode == 201 || res.statusCode == 200) {
        setState(() => _currentOtp = jsonDecode(res.body)['otp']);
        _statsTimer = Timer.periodic(const Duration(seconds: 5), (_) => _fetchStats());
      } else {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to start: ${jsonDecode(res.body)['error'] ?? 'Unknown'}'), backgroundColor: Colors.red));
      }
    } catch (e) {
      debugPrint('Error starting session: $e');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
    } finally { if(mounted) setState(() => _isLoading = false); }
  }

  Future<void> _stopAttendanceSession() async {
    setState(() => _isLoading = true);
    try {
      final res = await http.post(Uri.parse('$baseUrl/attendance/stop-session'), headers: {'Content-Type': 'application/json'}, body: jsonEncode({
        'auth0Id': Provider.of<AuthService>(context, listen: false).userProfile?.sub,
        'section': _selectedSection,
      }));
      if (res.statusCode == 200) {
        _statsTimer?.cancel();
        setState(() { _currentOtp = null; _stats = {'marked': [], 'scanned': [], 'absent': []}; });
      }
    } finally { if(mounted) setState(() => _isLoading = false); }
  }

  Widget _buildHomeTab(Map<String, dynamic>? user) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Welcome, ${user?['name'] ?? 'Teacher'}!', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Color(0xFF3E3636))).animate().fadeIn(),
          const SizedBox(height: 24),
          const Text('Official Info', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF6B4EE6))),
          _buildDetailRow(Icons.badge, 'Teacher ID:', user?['roll'] ?? 'N/A'),
          _buildDetailRow(Icons.school, 'Department:', user?['section'] ?? 'N/A'),
          _buildDetailRow(Icons.location_on, 'Campus:', user?['campus'] ?? 'N/A'),
          const SizedBox(height: 24),
          const Text('Personal Details', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF6B4EE6))),
          _buildDetailRow(Icons.email, 'Email:', user?['email'] ?? 'N/A'),
          _buildDetailRow(Icons.cake, 'DOB:', user?['dob'] ?? 'N/A'),
          const SizedBox(height: 32),
          const Text('Quick Actions', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.grey)),
          const SizedBox(height: 16),
          _buildFeatureCard('Attendance', Icons.how_to_reg, const Color(0xFF6B4EE6), () => setState(() => _selectedIndex = 1)),
          const SizedBox(height: 16),
          _buildFeatureCard('Notices', Icons.notifications, const Color(0xFF52B67D), () => setState(() => _selectedIndex = 2)),
          const SizedBox(height: 16),
          _buildFeatureCard('Assignments', Icons.assignment, const Color(0xFFF77F00), () => setState(() => _selectedIndex = 3)),
          const SizedBox(height: 100),
        ],
      ),
    );
  }

  Widget _buildDetailRow(IconData i, String l, String v) => Padding(padding: const EdgeInsets.symmetric(vertical: 12.0), child: Row(children: [Icon(i, size: 22, color: Colors.grey[500]), const SizedBox(width: 16), Text(l, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)), Expanded(child: Text(v, textAlign: TextAlign.right))]));

  Widget _buildFeatureCard(String t, IconData i, Color c, VoidCallback o) => GestureDetector(onTap: o, child: Container(padding: const EdgeInsets.all(24), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: [BoxShadow(color: c.withValues(alpha: 0.1), blurRadius: 20, offset: const Offset(0, 10))]), child: Row(children: [Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: c.withValues(alpha: 0.1), shape: BoxShape.circle), child: Icon(i, color: c, size: 30)), const SizedBox(width: 20), Text(t, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)), const Spacer(), const Icon(Icons.arrow_forward_ios, size: 18, color: Colors.grey)]))).animate().slideY(begin: 0.2);

  Widget _buildAttendanceTab() => SingleChildScrollView(
    padding: const EdgeInsets.all(16),
    child: Column(
      children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Manage Attendance', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF6B4EE6))),
              const SizedBox(height: 24),
              TextField(controller: _subjectController, readOnly: true, decoration: InputDecoration(labelText: 'Department', filled: true, fillColor: Colors.grey[100], border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none))),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(value: _selectedSection, decoration: InputDecoration(labelText: 'Select Section', filled: true, fillColor: Colors.grey[100], border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)), items: _sections.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(), onChanged: (v) => setState(() { _selectedSection = v; _currentOtp = null; })),
              const SizedBox(height: 24),
              if (_currentOtp != null) ...[
                Container(padding: const EdgeInsets.symmetric(vertical: 30), width: double.infinity, decoration: BoxDecoration(color: const Color(0xFFF0EDFF), borderRadius: BorderRadius.circular(20)), child: Column(children: [const Text('Class OTP Code'), const SizedBox(height: 12), Text(_currentOtp!, style: const TextStyle(fontSize: 48, fontWeight: FontWeight.bold, letterSpacing: 12, color: Color(0xFF6B4EE6)))] )).animate().scale(),
                const SizedBox(height: 24),
                _buildLiveStats(),
              ],
              const SizedBox(height: 24),
              Row(children: [Expanded(child: SizedBox(height: 55, child: ElevatedButton(onPressed: _currentOtp == null ? _startAttendanceSession : null, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF6B4EE6), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))), child: const Text('START SESSION', style: TextStyle(color: Colors.white))))), if (_currentOtp != null) ...[const SizedBox(width: 16), Expanded(child: SizedBox(height: 55, child: ElevatedButton(onPressed: _stopAttendanceSession, style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))), child: const Text('STOP', style: TextStyle(color: Colors.white)))))]]),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _buildLiveStats() {
    int total = (_stats['marked']?.length ?? 0) + (_stats['scanned']?.length ?? 0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [_statBox('On Campus', total, Colors.blue), _statBox('Marked', _stats['marked']?.length ?? 0, Colors.green), _statBox('Absent', _stats['scanned']?.length ?? 0, Colors.orange)]),
        const SizedBox(height: 24),
        _studentChipList('Marked', _stats['marked'], Colors.green, Icons.check_circle),
        _studentChipList('Absent for Class', _stats['scanned'], Colors.orange, Icons.warning),
      ],
    );
  }

  Widget _statBox(String l, int c, Color col) => Column(children: [Text(c.toString(), style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: col)), Text(l, style: const TextStyle(fontSize: 10, color: Colors.grey))]);

  Widget _studentChipList(String t, List? s, Color c, IconData i) {
    if (s == null || s.isEmpty) return const SizedBox();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: c)), const SizedBox(height: 8), Wrap(spacing: 8, children: s.map((x) => Chip(label: Text('${x['name']} (${x['roll']})', style: const TextStyle(fontSize: 10)), backgroundColor: c.withValues(alpha: 0.1), avatar: Icon(i, size: 14, color: c))).toList()), const SizedBox(height: 16)]);
  }

  Widget _buildNoticeTab() => SingleChildScrollView(
    padding: const EdgeInsets.all(16),
    child: Column(
      children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_editingNoticeId != null ? 'Edit Notice' : 'Publish Notice', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF52B67D))),
              const SizedBox(height: 20),
              TextField(controller: _noticeTitleController, decoration: InputDecoration(labelText: 'Title', filled: true, fillColor: Colors.grey[100], border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none))),
              const SizedBox(height: 16),
              TextField(controller: _noticeContentController, maxLines: 3, decoration: InputDecoration(labelText: 'Content', filled: true, fillColor: Colors.grey[100], border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none))),
              const SizedBox(height: 16),
              const Text('Visible To:', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
              Wrap(spacing: 8, children: _sections.map((s) => FilterChip(label: Text(s, style: const TextStyle(fontSize: 10)), selected: _noticeVisibleTo.contains(s), onSelected: (v) => setState(() { if(v) _noticeVisibleTo.add(s); else _noticeVisibleTo.remove(s); }))).toList()),
              const SizedBox(height: 16),
              OutlinedButton.icon(onPressed: () async { final r = await FilePicker.platform.pickFiles(allowMultiple: true); if(r!=null) setState(() => _noticeFiles.addAll(r.files)); }, icon: const Icon(Icons.attach_file), label: const Text('Add Attachments')),
              Wrap(spacing: 8, children: _noticeFiles.map((f) => Chip(label: Text(f.name, style: const TextStyle(fontSize: 10)), onDeleted: () => setState(() => _noticeFiles.remove(f)))).toList()),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(child: SizedBox(height: 50, child: ElevatedButton(onPressed: _isLoading ? null : _publishNotice, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF52B67D)), child: _isLoading ? const CircularProgressIndicator(color: Colors.white) : Text(_editingNoticeId != null ? 'UPDATE' : 'PUBLISH', style: const TextStyle(color: Colors.white))))),
                  if(_editingNoticeId != null) ...[
                    const SizedBox(width: 12),
                    TextButton(onPressed: () => setState(() { _editingNoticeId = null; _noticeTitleController.clear(); _noticeContentController.clear(); _noticeVisibleTo = []; _noticeFiles = []; }), child: const Text('Cancel', style: TextStyle(color: Colors.grey))),
                  ]
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 32),
        _buildPastList('Past Notices', _isLoadingPastNotices, _pastNotices, (n) => _deleteNotice(n['_id']), onEdit: _editNotice),
      ],
    ),
  );

  Widget _buildAssignmentTab() => SingleChildScrollView(
    padding: const EdgeInsets.all(16),
    child: Column(
      children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_editingAssignmentId != null ? 'Edit Assignment' : 'Create Assignment', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFFF77F00))),
              const SizedBox(height: 20),
              TextField(controller: _assignmentTitleController, decoration: InputDecoration(labelText: 'Title', filled: true, fillColor: Colors.grey[100], border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none))),
              const SizedBox(height: 16),
              TextField(controller: _assignmentDescController, maxLines: 3, decoration: InputDecoration(labelText: 'Instructions', filled: true, fillColor: Colors.grey[100], border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none))),
              const SizedBox(height: 16),
              InkWell(onTap: () async { final d = await showDatePicker(context: context, initialDate: DateTime.now().add(const Duration(days: 1)), firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 365))); if(d!=null) setState(() => _assignmentDeadline = d); }, child: Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: Colors.grey[100], borderRadius: BorderRadius.circular(12)), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(_assignmentDeadline == null ? 'Set Deadline' : 'Due: ${DateFormat('MMM dd').format(_assignmentDeadline!)}'), const Icon(Icons.calendar_today, color: Color(0xFFF77F00))]))),
              const SizedBox(height: 16),
              const Text('Visible To:', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
              Wrap(spacing: 8, children: _sections.map((s) => FilterChip(label: Text(s, style: const TextStyle(fontSize: 10)), selected: _assignmentVisibleTo.contains(s), onSelected: (v) => setState(() { if(v) _assignmentVisibleTo.add(s); else _assignmentVisibleTo.remove(s); }))).toList()),
              const SizedBox(height: 16),
              OutlinedButton.icon(onPressed: () async { final r = await FilePicker.platform.pickFiles(allowMultiple: true); if(r!=null) setState(() => _assignmentFiles.addAll(r.files)); }, icon: const Icon(Icons.attach_file), label: const Text('Add Attachments')),
              Wrap(spacing: 8, children: _assignmentFiles.map((f) => Chip(label: Text(f.name, style: const TextStyle(fontSize: 10)), onDeleted: () => setState(() => _assignmentFiles.remove(f)))).toList()),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(child: SizedBox(height: 50, child: ElevatedButton(onPressed: _isLoading ? null : _publishAssignment, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFF77F00)), child: _isLoading ? const CircularProgressIndicator(color: Colors.white) : Text(_editingAssignmentId != null ? 'UPDATE' : 'POST', style: TextStyle(color: Colors.white))))),
                  if(_editingAssignmentId != null) ...[
                    const SizedBox(width: 12),
                    TextButton(onPressed: () => setState(() { _editingAssignmentId = null; _assignmentTitleController.clear(); _assignmentDescController.clear(); _assignmentVisibleTo = []; _assignmentFiles = []; _assignmentDeadline = null; }), child: const Text('Cancel', style: TextStyle(color: Colors.grey))),
                  ]
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 32),
        _buildPastList('Past Assignments', _isLoadingPastAssignments, _pastAssignments, (a) => _deleteAssignment(a['_id']), isAssignment: true, onEdit: _editAssignment),
      ],
    ),
  );

  Widget _buildPastList(String t, bool l, List d, Function(dynamic) del, {bool isAssignment = false, required Function(dynamic) onEdit}) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(t, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      const SizedBox(height: 16),
      l ? const Center(child: CircularProgressIndicator()) : d.isEmpty ? const Text('Nothing found.', style: TextStyle(color: Colors.grey)) : ListView.builder(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), itemCount: d.length, itemBuilder: (c, i) {
        final item = d[i];
        return Card(margin: const EdgeInsets.only(bottom: 12), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)), child: ListTile(
          title: Text(item['title'] ?? 'Untitled', style: const TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text('To: ${(item['visibleTo'] as List? ?? []).join(", ")}'),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton(icon: const Icon(Icons.edit_outlined, color: Colors.blue), onPressed: () => onEdit(item)),
            if(isAssignment) IconButton(icon: const Icon(Icons.people_outline, color: Colors.green), onPressed: () => _showSubmissions(item)),
            IconButton(icon: const Icon(Icons.delete_outline, color: Colors.redAccent), onPressed: () => del(item)),
          ]),
        ));
      }),
      const SizedBox(height: 100),
    ],
  );

  Future<void> _deleteNotice(String id) async { try { final res = await http.delete(Uri.parse('$baseUrl/notices/$id')); if(res.statusCode == 200) _fetchPastNotices(); } catch(e) { debugPrint('$e'); } }
  Future<void> _deleteAssignment(String id) async { try { final res = await http.delete(Uri.parse('$baseUrl/assignments/$id')); if(res.statusCode == 200) _fetchPastAssignments(); } catch(e) { debugPrint('$e'); } }

  @override
  Widget build(BuildContext context) {
    final user = Provider.of<AuthService>(context).backendUser;
    if (user != null && user['section'] != null && _subjectController.text.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_subjectController.text.isEmpty && mounted) {
          setState(() => _subjectController.text = user['section'].toString());
        }
      });
    }
    final pages = [_buildHomeTab(user), _buildAttendanceTab(), _buildNoticeTab(), _buildAssignmentTab()];
    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      appBar: AppBar(title: Row(children: [Image.asset('assets/images/company_logo.png', height: 32), const SizedBox(width: 8), Text(['Dashboard', 'Attendance', 'Notices', 'Assignments'][_selectedIndex], style: const TextStyle(color: Colors.black87, fontWeight: FontWeight.bold))]), backgroundColor: Colors.transparent, elevation: 0, actions: [IconButton(icon: const Icon(Icons.logout, color: Colors.black87), onPressed: () async { await Provider.of<AuthService>(context, listen: false).logout(); Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const LoginScreen())); })]),
      body: Stack(children: [IndexedStack(index: _selectedIndex, children: pages), if (_isLoading) Container(color: Colors.black12, child: const Center(child: CircularProgressIndicator()))]),
      bottomNavigationBar: Container(decoration: BoxDecoration(boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 20, offset: const Offset(0, -5))]), child: ClipRRect(borderRadius: const BorderRadius.vertical(top: Radius.circular(30)), child: BottomNavigationBar(currentIndex: _selectedIndex, onTap: (i) => setState(() => _selectedIndex = i), backgroundColor: Colors.white, selectedItemColor: const Color(0xFF6B4EE6), unselectedItemColor: Colors.grey[400], type: BottomNavigationBarType.fixed, items: const [BottomNavigationBarItem(icon: Icon(Icons.home_rounded), label: 'Home'), BottomNavigationBarItem(icon: Icon(Icons.how_to_reg), label: 'Attendance'), BottomNavigationBarItem(icon: Icon(Icons.notifications), label: 'Notices'), BottomNavigationBarItem(icon: Icon(Icons.assignment), label: 'Assignments')]))),
    );
  }
}