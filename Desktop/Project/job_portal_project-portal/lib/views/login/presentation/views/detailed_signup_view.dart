import 'package:flutter/material.dart';

class DetailedSignupView extends StatelessWidget {
  const DetailedSignupView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Detailed Signup")),
      body: const Center(
        child: Text(
          "Complete your signup details here.",
          style: TextStyle(fontSize: 16),
        ),
      ),
    );
  }
}
