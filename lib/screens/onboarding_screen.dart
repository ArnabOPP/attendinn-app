import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../main.dart'; // Corrected path to main.dart

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _controller = PageController();
  int _currentPage = 0;

  final List<Map<String, String>> onboardingData = [
    {
      "title": "Welcome\n\nIT'S TIME TO SAY\nPresent Sir !!\nbut In A Smarter Way",
      "image": "assets/images/onboarding1.png",
    },
    {
      "title": "Welcome\n\nIT'S TIME TO\nSee your Attendance\nbut In A Smarter Way",
      "image": "assets/images/onboarding2.png",
    },
    {
      "title": "Welcome\n\nIT'S TIME TO\nBe Smarter\nbut In A Smarter Way",
      "image": "assets/images/onboarding3.png",
    }
  ];

  Future<void> _completeOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('has_seen_onboarding', true);
    if (!mounted) return;

    // FIXED: Removed 'const' and used the correct class name from main.dart
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => const AttendinnApp(hasSeenOnboarding: true),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          PageView.builder(
            controller: _controller,
            onPageChanged: (value) {
              setState(() {
                _currentPage = value;
              });
            },
            itemCount: onboardingData.length,
            itemBuilder: (context, index) {
              return OnboardingContent(
                title: onboardingData[index]["title"]!,
                image: onboardingData[index]["image"]!,
              );
            },
          ),
          Positioned(
            bottom: 40,
            left: 20,
            right: 20,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: List.generate(
                    onboardingData.length,
                        (index) => buildDot(index, context),
                  ),
                ),
                FloatingActionButton(
                  onPressed: () {
                    if (_currentPage == onboardingData.length - 1) {
                      _completeOnboarding();
                    } else {
                      _controller.nextPage(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeIn,
                      );
                    }
                  },
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF6B4EE6),
                  elevation: 2,
                  child: Icon(
                    _currentPage == onboardingData.length - 1
                        ? Icons.check
                        : Icons.arrow_forward_ios,
                  ),
                ),
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget buildDot(int index, BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      margin: const EdgeInsets.only(right: 5),
      height: 10,
      width: _currentPage == index ? 20 : 10,
      decoration: BoxDecoration(
        color: _currentPage == index ? const Color(0xFF6B4EE6) : Colors.grey.shade300,
        borderRadius: BorderRadius.circular(5),
      ),
    );
  }
}

class OnboardingContent extends StatelessWidget {
  final String title;
  final String image;

  const OnboardingContent({
    super.key,
    required this.title,
    required this.image,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          flex: 2,
          child: Padding(
            padding: const EdgeInsets.only(top: 60.0, left: 20, right: 20),
            child: Column(
              children: [
                const SizedBox(height: 40),
                Image.asset('assets/images/company_logo.png', height: 60)
                    .animate()
                    .fade(duration: 500.ms)
                    .slideY(begin: -0.2, end: 0, curve: Curves.easeOutQuad),
                const SizedBox(height: 10),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: Colors.black87,
                  ),
                ).animate(delay: 200.ms)
                    .fade(duration: 500.ms)
                    .slideY(begin: 0.2, end: 0, curve: Curves.easeOutQuad),
              ],
            ),
          ),
        ),
        Expanded(
          flex: 3,
          child: Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              color: Color(0xFFDCD6F7),
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(80),
              ),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(80),
              ),
              child: Image.asset(
                image,
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
              ),
            ),
          ).animate(delay: 300.ms)
              .fadeIn(duration: 600.ms)
              .moveX(begin: 50, end: 0, curve: Curves.easeOutQuint),
        ),
      ],
    );
  }
}