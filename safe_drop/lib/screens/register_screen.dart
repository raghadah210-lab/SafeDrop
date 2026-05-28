import 'package:flutter/material.dart';
import 'package:crypto/crypto.dart';
import 'dart:convert';
import '../services/api_service.dart';
import '../services/secure_storage_service.dart';
import '../models/user.dart';
import 'accounts_screen.dart';

class RegisterScreen extends StatefulWidget {
  @override
  _RegisterScreenState createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _nationalIdController = TextEditingController();
  String _selectedRole = 'holder';
  bool _isLoading = false;

  Future<void> _register() async {
    if (_nameController.text.isEmpty || _addressController.text.isEmpty || _nationalIdController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('الرجاء ملء جميع الحقول')),
      );
      return;
    }

    setState(() => _isLoading = true);

    Map<String, dynamic> result;

    if (_selectedRole == 'holder') {
      result = await ApiService.registerHolder(
        name: _nameController.text,
        address: _addressController.text,
        nationalId: _nationalIdController.text,
      );
    } else {
      result = await ApiService.registerVerifier(
        name: _nameController.text,
        address: _addressController.text,
        nationalId: _nationalIdController.text,
      );
    }

    print("📱 Registration response: ${result['status']}");
    print("📱 Response data: ${result['data']}");

    if (result['status'] == 'success') {
      final userData = result['data'];

      // ✅ التأكد من وجود التوكن
      if (userData['wallet_token'] == null || userData['wallet_token'].isEmpty) {
        print("❌ ERROR: wallet_token is missing!");
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('خطأ: لم يتم استلام التوكن من الخادم')),
        );
        setState(() => _isLoading = false);
        return;
      }

      print("✅ wallet_token received: ${userData['wallet_token'].substring(0, 50)}...");

      final user = User(
        did: userData['did'],
        role: _selectedRole,
        name: userData['name'],
        address: userData['address'],
        nationalId: _nationalIdController.text,
        identityHash: userData['identity_hash'],
        walletToken: userData['wallet_token'],  // ✅ يجب أن يكون موجوداً
        walletId: userData['wallet_id'],
        walletKey: userData['wallet_key'],
        createdAt: DateTime.now(),
      );

      // ✅ حفظ الحساب مع التوكن
      await SecureStorageService.saveAccount(user);

      // ✅ التحقق من الحفظ
      final savedUser = await SecureStorageService.getAccount(userData['did']);
      if (savedUser != null && savedUser.walletToken != null) {
        print("✅ User saved successfully with token: ${savedUser.walletToken!.substring(0, 50)}...");
      } else {
        print("❌ ERROR: Failed to save user or token missing after save!");
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم التسجيل بنجاح! DID: ${userData['did'].substring(0, 30)}...')),
      );

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => AccountsScreen()),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('فشل التسجيل: ${result['message']}')),
      );
    }

    setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('تسجيل جديد')),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
            DropdownButtonFormField<String>(
              value: _selectedRole,
              decoration: InputDecoration(
                labelText: 'الدور',
                border: OutlineInputBorder(),
              ),
              items: [
                DropdownMenuItem(value: 'holder', child: Text('Holder (عميل)')),
                DropdownMenuItem(value: 'verifier', child: Text('Verifier (مندوب)')),
                DropdownMenuItem(value: 'issuer', child: Text('Issuer (شركة شحن) - حساب افتراضي')),
              ],
              onChanged: (value) => setState(() => _selectedRole = value!),
            ),
            SizedBox(height: 16),
            if (_selectedRole != 'issuer') ...[
              TextField(
                controller: _nameController,
                decoration: InputDecoration(labelText: 'الاسم الكامل', border: OutlineInputBorder()),
              ),
              SizedBox(height: 16),
              TextField(
                controller: _addressController,
                decoration: InputDecoration(labelText: 'العنوان', border: OutlineInputBorder()),
              ),
              SizedBox(height: 16),
              TextField(
                controller: _nationalIdController,
                decoration: InputDecoration(labelText: 'رقم الهوية', border: OutlineInputBorder()),
                keyboardType: TextInputType.number,
              ),
            ],
            if (_selectedRole == 'issuer') ...[
              SizedBox(height: 16),
              Container(
                padding: EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.blue[50],
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Icon(Icons.business_center, size: 50, color: Colors.blue),
                    SizedBox(height: 8),
                    Text('حساب Issuer افتراضي', style: TextStyle(fontWeight: FontWeight.bold)),
                    Text('DID: TrK8P4QuEn1j2eSR2dV8wt', style: TextStyle(fontSize: 12)),
                  ],
                ),
              ),
            ],
            SizedBox(height: 30),
            _isLoading
                ? CircularProgressIndicator()
                : ElevatedButton(
              onPressed: _register,
              style: ElevatedButton.styleFrom(minimumSize: Size(double.infinity, 50)),
              child: Text('تسجيل'),
            ),
          ],
        ),
      ),
    );
  }
}