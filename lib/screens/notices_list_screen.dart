import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';
import 'notice_detail_screen.dart';

class NoticesListScreen extends StatelessWidget {
  final List<dynamic> notices;

  const NoticesListScreen({Key? key, required this.notices}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      appBar: AppBar(
        title: Row(
          children: [
            Image.asset('assets/images/company_logo.png', height: 28),
            const SizedBox(width: 8),
            const Text('All Notices', style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold)),
          ],
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black87),
      ),
      body: notices.isEmpty 
          ? const Center(child: Text('No notices available.', style: TextStyle(color: Colors.grey)))
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: notices.length,
              itemBuilder: (context, index) {
                final notice = notices[index];
                final authorName = notice['author']?['name'] ?? 'Unknown Author';
                final date = notice['date'] != null 
                    ? DateFormat('MMM d').format(DateTime.parse(notice['date'])) 
                    : '';

                return GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => NoticeDetailScreen(notice: notice),
                      ),
                    );
                  },
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10, offset: const Offset(0, 4))],
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          height: 50, width: 50,
                          decoration: BoxDecoration(color: const Color(0xFFE8F6EF), borderRadius: BorderRadius.circular(12)),
                          child: const Icon(Icons.campaign, color: Color(0xFF52B67D)),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(notice['title'] ?? 'Notice', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF3E3636))),
                              const SizedBox(height: 4),
                              Text('Posted by $authorName • $date', style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right, color: Colors.grey),
                      ],
                    ),
                  ),
                ).animate().slideY(begin: 0.1, duration: 400.ms, delay: (index * 50).ms);
              },
            ),
    );
  }
}
