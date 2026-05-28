import 'package:flutter/material.dart';
import 'package:safe_drop/screens/register_screen.dart';
import 'accounts_screen.dart';
import '../services/secure_storage_service.dart';
import '../models/user.dart';

class SplashScreen extends StatefulWidget {
  @override
  _SplashScreenState createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _checkAndCreateDefaultAccounts();
  }

  Future<void> _checkAndCreateDefaultAccounts() async {
    await Future.delayed(Duration(seconds: 2));

    final accounts = await SecureStorageService.getAccounts();

    // التحقق من وجود حساب Issuer الافتراضي
    bool hasIssuer = accounts.containsKey("3Ee4zUBmdh2NPz8iv8MtmV");

    if (!hasIssuer) {
      // إضافة حساب Issuer الافتراضي
      final defaultIssuer = User.createDefaultIssuer();
      await SecureStorageService.saveAccount(defaultIssuer);
      print("✅ تم إضافة حساب Issuer الافتراضي");
    }

    // التحقق من وجود حسابات أخرى
    final updatedAccounts = await SecureStorageService.getAccounts();

    if (updatedAccounts.isEmpty) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => RegisterScreen()),
      );
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => AccountsScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.qr_code_scanner, size: 100, color: Colors.blue),
            SizedBox(height: 20),
            CircularProgressIndicator(),
            SizedBox(height: 20),
            Text('نظام الشحن اللامركزي', style: TextStyle(fontSize: 18)),
            SizedBox(height: 10),
            Text('جاري تحميل الحسابات...', style: TextStyle(fontSize: 12, color: Colors.grey)),
          ],
        ),
      ),
    );
  }
}