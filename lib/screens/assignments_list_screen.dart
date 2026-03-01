import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';
import 'assignment_detail_screen.dart';

class AssignmentsListScreen extends StatelessWidget {
  final List<dynamic> assignments;

  const AssignmentsListScreen({Key? key, required this.assignments}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      appBar: AppBar(
        title: Row(
          children: [
            Image.asset('assets/images/company_logo.png', height: 28),
            const SizedBox(width: 8),
            const Text('All Assignments', style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold)),
          ],
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black87),
      ),
      body: assignments.isEmpty
          ? const Center(child: Text('No Course Assignments Available', style: TextStyle(color: Colors.grey, fontSize: 16)))
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: assignments.length,
              itemBuilder: (context, index) {
                final assignment = assignments[index];
                final title = assignment['title'] ?? 'Assignment';
                final authorName = assignment['author']?['name'] ?? 'Teacher';
                final hasDeadline = assignment['deadline'] != null;
                final deadlineText = hasDeadline ? DateFormat('MMM d, yyyy').format(DateTime.parse(assignment['deadline'])) : 'No Deadline';

                return Card(
                  margin: const EdgeInsets.only(bottom: 16),
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () {
                      Navigator.push(context, MaterialPageRoute(builder: (_) => AssignmentDetailScreen(assignment: assignment)));
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF3E3636)))),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFF0E0),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text('Due $deadlineText', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFFF77F00))),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              const Icon(Icons.person, size: 16, color: Colors.grey),
                              const SizedBox(width: 6),
                              Text(authorName, style: const TextStyle(color: Colors.grey, fontSize: 14)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ).animate().slideY(begin: 0.1, duration: (400 + (index * 100)).ms);
              },
            ),
    );
  }
}
