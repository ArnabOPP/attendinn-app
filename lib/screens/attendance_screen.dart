import 'package:flutter/material.dart';

class AttendanceScreen extends StatelessWidget {
  const AttendanceScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // In reality, you would normally fetch this list from the backend here using a FutureBuilder.
    return Scaffold(
      appBar: AppBar(title: const Text('Attendance History')),
      body: ListView.builder(
        itemCount: 10,
        itemBuilder: (context, index) {
          return ListTile(
            leading: const Icon(Icons.check_circle, color: Colors.green),
            title: Text('Computer Science 101'),
            subtitle: Text('Oct ${10 - index}, 2023'),
            trailing: const Text('Present'),
          );
        },
      ),
    );
  }
}
