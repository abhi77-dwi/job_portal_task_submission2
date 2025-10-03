import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:job_portal/utils/storage/shared_preference.dart';
import 'package:job_portal/views/Bottom_Nav_Bar/Recruiter_Bottom_Nav_Bar.dart';
import 'package:job_portal/views/Bottom_Nav_Bar/Student_Bottom_Nav_Bar.dart';
import 'package:job_portal/views/login/presentation/views/detailed_signup_view.dart';
import 'package:job_portal/views/login/presentation/views/email_verification_view.dart';
import 'package:job_portal/views/login/presentation/views/login_page_first_view.dart';

import 'injection_container.dart';

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  final _prefs = sl<PreferencesManager>();
  late int profileStatus;
  late String? token;
  late String? userType;

  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    token = _prefs.getToken();
    userType = _prefs.getUserType()?.toLowerCase();
    profileStatus = _prefs.getProfileStatus() ?? 0;
    _checkProfileStatus();
  }

  Future<void> _checkProfileStatus() async {
    if (token != null) {
      final updatedStatus = await BackendApi.getProfileStatus(token!);
      debugPrint("Fetched profile status: $updatedStatus");

      setState(() {
        profileStatus = updatedStatus;
        _prefs.setProfileStatus(updatedStatus); // save locally
        isLoading = false;
      });
    } else {
      setState(() {
        isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (token == null) return LogInPage1();

    if (userType == 'student') {
      switch (profileStatus) {
        case 0:
          return  Student_Bottom_Nav_bar();
        case 1:
          return  DetailedSignupView();
        case 2:
          return  EmailVerificationView();
        default:
          return LogInPage1();
      }
    } else if (userType == 'company') {
      return RecruiterBottomNavBar();
    }

    return LogInPage1();
  }
}

class BackendApi {
  static Future<int> getProfileStatus(String token) async {
    try {
      final response = await http.get(
        Uri.parse("http://bvrcrafts.com:5000/api/user-details/getUserDetails"),
        headers: {
          "Authorization": "Bearer $token",
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        // API ke hisaab se status handle
        if (data.containsKey('data') && data['data'].containsKey('status')) {
          return data['data']['status'];
        }

        return data['status'] ?? 0;
      } else {
        debugPrint("Failed to fetch profile status: ${response.statusCode}");
        return 0;
      }
    } catch (e) {
      debugPrint("Error fetching profile status: $e");
      return 0;
    }
  }
}
