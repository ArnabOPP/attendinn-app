import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'services/auth_service.dart';
import 'services/notification_service.dart';
import 'screens/onboarding_screen.dart';
import 'screens/login_screen.dart';
import 'screens/teacher_dashboard.dart';
import 'screens/student_dashboard.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  await NotificationService().initialize();

  final prefs = await SharedPreferences.getInstance();
  final hasSeenOnboarding = prefs.getBool('has_seen_onboarding') ?? false;

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthService()),
      ],
      child: AttendinnApp(hasSeenOnboarding: hasSeenOnboarding),
    ),
  );
}

class AttendinnApp extends StatelessWidget {
  final bool hasSeenOnboarding;
  const AttendinnApp({Key? key, required this.hasSeenOnboarding}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Attendinn',
      theme: ThemeData(
        scaffoldBackgroundColor: const Color(0xFFF8F9FA),
        fontFamily: 'Inter',
      ),
      home: FutureBuilder(
        // Force the app to wait for the saved token check
        future: Provider.of<AuthService>(context, listen: false).checkPersistentLogin(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(body: Center(child: CircularProgressIndicator()));
          }

          return Consumer<AuthService>(
            builder: (context, auth, _) {
              if (auth.isAuthenticated && auth.userProfile != null) {
                return auth.userProfile!.isTeacher
                    ? const TeacherHomePage()
                    : const StudentHomePage();
              }
              return hasSeenOnboarding ? const LoginScreen() : const OnboardingScreen();
            },
          );
        },
      ),
    );
  }
}