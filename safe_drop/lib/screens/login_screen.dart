import 'package:flutter/material.dart';
import '../models/user.dart';
import '../services/api_service.dart';
import '../services/secure_storage_service.dart';
import 'accounts_screen.dart';
import 'holder_dashboard.dart';
import 'verifier_dashboard.dart';
import 'issuer_dashboard.dart';

class LoginScreen extends StatefulWidget {
  final User user;
  LoginScreen({required this.user});

  @override
  _LoginScreenState createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _isLoading = false;

  Future<void> _login() async {
    setState(() => _isLoading = true);

    final result = await ApiService.login(
      did: widget.user.did,
      role: widget.user.role,
    );

    if (result['status'] == 'success') {
      if (widget.user.role == 'holder') {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => HolderDashboard(user: widget.user)),
        );
      } else if (widget.user.role == 'verifier') {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => VerifierDashboard(user: widget.user)),
        );
      } else if (widget.user.role == 'issuer') {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => IssuerDashboard(user: widget.user)),
        );
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('فشل تسجيل الدخول: ${result['message']}')),
      );
    }

    setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('تسجيل الدخول'),
        leading: IconButton(
          icon: Icon(Icons.arrow_back),
          onPressed: () {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (_) => AccountsScreen()),
            );
          },
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircleAvatar(
              radius: 50,
              backgroundColor: widget.user.role == 'issuer' ? Colors.blue :
              (widget.user.role == 'holder' ? Colors.green : Colors.orange),
              child: Icon(
                widget.user.role == 'issuer' ? Icons.business :
                (widget.user.role == 'holder' ? Icons.person : Icons.verified),
                size: 50,
                color: Colors.white,
              ),
            ),
            SizedBox(height: 24),
            Text(widget.user.name, style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            SizedBox(height: 8),
            Text(widget.user.did, style: TextStyle(fontSize: 12, color: Colors.grey)),
            SizedBox(height: 8),
            Chip(
              label: Text(
                widget.user.role == 'issuer' ? 'شركة شحن' : (widget.user.role == 'holder' ? 'عميل' : 'مندوب'),
                style: TextStyle(color: Colors.white),
              ),
              backgroundColor: widget.user.role == 'issuer' ? Colors.blue :
              (widget.user.role == 'holder' ? Colors.green : Colors.orange),
            ),
            SizedBox(height: 48),
            _isLoading
                ? CircularProgressIndicator()
                : ElevatedButton(
              onPressed: _login,
              style: ElevatedButton.styleFrom(minimumSize: Size(double.infinity, 50)),
              child: Text('دخول'),
            ),
          ],
        ),
      ),
    );
  }
}