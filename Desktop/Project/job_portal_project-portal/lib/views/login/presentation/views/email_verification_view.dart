import 'package:flutter/material.dart';

class EmailVerificationView extends StatelessWidget {
  const EmailVerificationView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Email Verification")),
      body:  Center(
        child: Text(
          "Please verify your email before continuing.",
          style: TextStyle(fontSize: 16),
        ),
      ),
    );
  }
}
