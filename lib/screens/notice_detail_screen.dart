import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

class NoticeDetailScreen extends StatelessWidget {
  final Map<String, dynamic> notice;

  const NoticeDetailScreen({Key? key, required this.notice}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final title = notice['title'] ?? 'No Title'; //
    final content = notice['content'] ?? 'No Content'; //
    // FIX: Safely access author object
    final authorName = notice['author'] is Map ? (notice['author']['name'] ?? 'Faculty') : 'Faculty';
    final date = notice['date'] != null
        ? DateFormat('MMMM d, yyyy - h:mm a').format(DateTime.parse(notice['date']))
        : 'Unknown Date'; //

    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5), //
      appBar: AppBar(
        title: Row(
          children: [
            Image.asset('assets/images/company_logo.png', height: 28),
            const SizedBox(width: 8),
            const Text('Notice Details', style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold)),
          ],
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black87),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 20, offset: const Offset(0, 5))],
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFF3E3636))),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Icon(Icons.person, color: Colors.grey, size: 20),
                      const SizedBox(width: 8),
                      Text(authorName, style: const TextStyle(color: Colors.grey, fontWeight: FontWeight.w500)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.access_time, color: Colors.grey, size: 20),
                      const SizedBox(width: 8),
                      Text(date, style: const TextStyle(color: Colors.grey)),
                    ],
                  ),
                  const Divider(height: 48, thickness: 1, color: Color(0xFFE8F6EF)),
                  Text(
                    content,
                    style: const TextStyle(fontSize: 16, height: 1.6, color: Color(0xFF3E3636)),
                  ),
                  // UPDATED SECTION: DISPLAY ATTACHMENTS (Cloudinary) & LINKS
                  if ((notice['links'] != null && (notice['links'] as List).isNotEmpty) || (notice['attachments'] != null && (notice['attachments'] as List).isNotEmpty))
                    Padding(
                      padding: const EdgeInsets.only(top: 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Attachments & Links', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
                          const SizedBox(height: 12),
                          if (notice['attachments'] != null)
                            ...((notice['attachments'] as List).map((attachment) {
                              return InkWell(
                                onTap: () async {
                                  final url = Uri.parse(attachment);
                                  if (await canLaunchUrl(url)) {
                                    await launchUrl(url, mode: LaunchMode.externalApplication);
                                  }
                                },
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE8F6EF),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.description, color: Color(0xFF52B67D)),
                                      const SizedBox(width: 12),
                                      Expanded(child: Text('View Attached File', style: const TextStyle(color: Color(0xFF52B67D), fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis)),
                                    ],
                                  ),
                                ),
                              );
                            }).toList()),

                          if (notice['links'] != null)
                            ...((notice['links'] as List).map((link) {
                              return InkWell(
                                onTap: () async {
                                  final url = Uri.parse(link);
                                  if (await canLaunchUrl(url)) {
                                    await launchUrl(url, mode: LaunchMode.externalApplication);
                                  } else {
                                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not launch link')));
                                  }
                                },
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF0F2F5),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.link, color: Color(0xFF6B4EE6)),
                                      const SizedBox(width: 12),
                                      Expanded(child: Text(link, style: const TextStyle(color: Color(0xFF6B4EE6), decoration: TextDecoration.underline), overflow: TextOverflow.ellipsis)),
                                    ],
                                  ),
                                ),
                              );
                            }).toList()),
                        ],
                      ),
                    ),
                ],
              ),
            ).animate().slideY(begin: 0.1, duration: 600.ms),
          ],
        ),
      ),
    );
  }
}