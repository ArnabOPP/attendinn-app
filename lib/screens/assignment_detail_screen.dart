import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/auth_service.dart';

class AssignmentDetailScreen extends StatefulWidget {
  final Map<String, dynamic> assignment;

  const AssignmentDetailScreen({Key? key, required this.assignment}) : super(key: key);

  @override
  State<AssignmentDetailScreen> createState() => _AssignmentDetailScreenState();
}

class _AssignmentDetailScreenState extends State<AssignmentDetailScreen> {
  PlatformFile? _selectedFile;
  bool _isLoading = false;
  String? _submittedFileUrl; // NEW: Tracks the existing submission link

  final String baseUrl = 'https://attendinn-backend.vercel.app/api';

  @override
  void initState() {
    super.initState();
    _checkExistingSubmission();
  }

  // UPDATED: Find if student has already submitted to show their work
  void _checkExistingSubmission() {
    final user = Provider.of<AuthService>(context, listen: false).backendUser;
    final submissions = widget.assignment['submissions'] as List? ?? [];

    final mySub = submissions.firstWhere(
          (sub) => sub != null && (sub['student'] is Map ? sub['student']['_id'] : sub['student']).toString() == user?['_id']?.toString(),
      orElse: () => null,
    );

    if (mySub != null) {
      setState(() => _submittedFileUrl = mySub['fileUrl']);
    }
  }

  Future<void> _pickFile() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png', 'doc', 'docx']
    );
    if (result != null) setState(() => _selectedFile = result.files.first);
  }

  Future<void> _launchURL(String urlString) async {
    final Uri url = Uri.parse(urlString);
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not open file')));
    }
  }

  Future<void> _handleUpload() async {
    if (_selectedFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select a file first.')));
      return;
    }

    setState(() => _isLoading = true);

    try {
      final authService = Provider.of<AuthService>(context, listen: false);
      final user = authService.backendUser;

      // 1. Upload to Cloudinary
      var uploadRequest = http.MultipartRequest('POST', Uri.parse('$baseUrl/upload'));

      String studentRoll = user?['roll'] ?? 'Unknown';
      String studentName = (user?['name'] ?? 'Student').replaceAll(' ', '_');
      String fileName = "${studentRoll}_${studentName}_${_selectedFile!.name}";

      uploadRequest.files.add(await http.MultipartFile.fromPath(
        'file',
        _selectedFile!.path!,
        filename: fileName,
      ));

      var uploadStream = await uploadRequest.send();
      var uploadResponse = await http.Response.fromStream(uploadStream);

      if (uploadResponse.statusCode == 200) {
        String cloudinaryUrl = jsonDecode(uploadResponse.body)['webViewLink'];

        // 2. Submit to MongoDB (API now supports replacement)
        final dbResponse = await http.post(
          Uri.parse('$baseUrl/assignments/${widget.assignment['_id']}/submit'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'auth0Id': authService.userProfile?.sub,
            'fileUrl': cloudinaryUrl,
          }),
        );

        if (dbResponse.statusCode == 200) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Submission Saved Successfully!'), backgroundColor: Colors.green)
            );
          }
          setState(() {
            _submittedFileUrl = cloudinaryUrl;
            _selectedFile = null;
          });
        } else {
          throw Exception(jsonDecode(dbResponse.body)['error'] ?? 'DB Error');
        }
      } else {
        throw Exception('Cloudinary upload failed');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red)
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.assignment;
    final title = a['title'] ?? 'Assignment';
    final desc = a['description'] ?? 'No Instructions provided.';
    final authorName = a['author'] is Map ? (a['author']['name'] ?? 'Teacher') : 'Teacher';
    final deadlineDate = a['deadline'] != null ? DateTime.parse(a['deadline']) : null;
    final isPastDeadline = deadlineDate != null && DateTime.now().isAfter(deadlineDate);

    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      appBar: AppBar(
          title: Row(
            children: [
              Image.asset('assets/images/company_logo.png', height: 28),
              const SizedBox(width: 8),
              const Text('Assignment Details', style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold)),
            ],
          ),
          backgroundColor: Colors.transparent,
          elevation: 0,
          iconTheme: const IconThemeData(color: Colors.black87)
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 20, offset: const Offset(0, 5))]),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(child: Text(title, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold))),
                      if (deadlineDate != null)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(color: isPastDeadline ? Colors.red[50] : Colors.orange[50], borderRadius: BorderRadius.circular(20)),
                          child: Text(isPastDeadline ? 'Past Due' : 'Due ${DateFormat('MMM d').format(deadlineDate)}', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: isPastDeadline ? Colors.red : Colors.orange[900])),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text('Posted by $authorName', style: const TextStyle(color: Colors.grey)),
                  const Divider(height: 40),
                  const Text('Instructions:', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF6B4EE6))),
                  const SizedBox(height: 8),
                  Text(desc, style: const TextStyle(fontSize: 16, height: 1.5)),
                  if (a['attachments'] != null && (a['attachments'] as List).isNotEmpty) ...[
                    const SizedBox(height: 24),
                    const Text('Attachments:', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
                    const SizedBox(height: 8),
                    ...(a['attachments'] as List).map((url) => InkWell(
                      onTap: () => _launchURL(url),
                      child: Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(color: Colors.blue[50], borderRadius: BorderRadius.circular(12)),
                          child: Row(children: const [Icon(Icons.link, color: Colors.blue), SizedBox(width: 12), Text('View Attachment', style: TextStyle(color: Colors.blue, fontWeight: FontWeight.bold))])
                      ),
                    )).toList()
                  ]
                ],
              ),
            ),
            const SizedBox(height: 32),
            const Text('Your Work', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),

            // NEW: SHOW CURRENT SUBMISSION TO STUDENT
            if (_submittedFileUrl != null)
              Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(color: Colors.green[50], borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.green.withOpacity(0.3))),
                  child: Row(
                    children: [
                      const Icon(Icons.check_circle, color: Colors.green),
                      const SizedBox(width: 12),
                      const Expanded(child: Text('Current Submission', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green))),
                      TextButton(onPressed: () => _launchURL(_submittedFileUrl!), child: const Text('VIEW')),
                    ],
                  )
              ),

            if (isPastDeadline)
              const Center(child: Text('Submissions are closed.', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)))
            else
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                child: Column(
                  children: [
                    Text(_submittedFileUrl == null ? 'Attach your file to submit' : 'Replace your submission', style: const TextStyle(color: Colors.grey, fontSize: 13)),
                    const SizedBox(height: 24),
                    OutlinedButton.icon(
                        onPressed: _pickFile,
                        icon: const Icon(Icons.upload_file, color: Color(0xFF6B4EE6)),
                        label: Text(_selectedFile == null ? 'Select File' : _selectedFile!.name, style: const TextStyle(color: Color(0xFF6B4EE6)))
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                        width: double.infinity,
                        height: 55,
                        child: ElevatedButton(
                            onPressed: _isLoading ? null : _handleUpload,
                            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF6B4EE6), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))),
                            child: _isLoading
                                ? const CircularProgressIndicator(color: Colors.white)
                                : Text(_submittedFileUrl == null ? 'SUBMIT ASSIGNMENT' : 'REPLACE SUBMISSION', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold))
                        )
                    )
                  ],
                ),
              )
          ],
        ),
      ),
    );
  }
}