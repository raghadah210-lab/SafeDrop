import 'package:flutter/material.dart';
import '../services/secure_storage_service.dart';
import '../models/user.dart';
import 'login_screen.dart';
import 'register_screen.dart';

class AccountsScreen extends StatefulWidget {
  @override
  _AccountsScreenState createState() => _AccountsScreenState();
}

class _AccountsScreenState extends State<AccountsScreen> {
  List<User> _accounts = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadAccounts();
  }

  Future<void> _loadAccounts() async {
    final accounts = await SecureStorageService.getAllUsers();
    setState(() {
      _accounts = accounts;
      _isLoading = false;
    });
  }

  Future<void> _deleteAccount(User user) async {
    if (user.did == "3Ee4zUBmdh2NPz8iv8MtmV") {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('لا يمكن حذف حساب Issuer الافتراضي'), behavior: SnackBarBehavior.floating),
      );
      return;
    }

    await SecureStorageService.deleteAccount(user.did);
    _loadAccounts();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('تم حذف حساب ${user.name}'), behavior: SnackBarBehavior.floating),
    );
  }

  Color _getRoleColor(String role) {
    switch (role) {
      case 'issuer': return Colors.blue;
      case 'holder': return Colors.green;
      case 'verifier': return Colors.orange;
      default: return Colors.grey;
    }
  }

  String _getRoleName(String role) {
    switch (role) {
      case 'issuer': return 'شركة شحن';
      case 'holder': return 'عميل';
      case 'verifier': return 'مندوب';
      default: return role;
    }
  }

  IconData _getRoleIcon(String role) {
    switch (role) {
      case 'issuer': return Icons.business;
      case 'holder': return Icons.person;
      case 'verifier': return Icons.verified;
      default: return Icons.account_circle;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: Text('الحسابات', style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
        elevation: 0,
        actions: [
          IconButton(
            icon: Icon(Icons.add_circle_outline),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => RegisterScreen()),
              ).then((_) => _loadAccounts());
            },
          ),
        ],
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator())
          : _accounts.isEmpty
          ? Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.account_circle, size: 100, color: Colors.grey[400]),
            SizedBox(height: 20),
            Text('لا توجد حسابات', style: TextStyle(fontSize: 18, color: Colors.grey[600])),
            SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => RegisterScreen()),
                ).then((_) => _loadAccounts());
              },
              icon: Icon(Icons.add),
              label: Text('إضافة حساب جديد'),
            ),
          ],
        ),
      )
          : ListView.builder(
        padding: EdgeInsets.all(16),
        itemCount: _accounts.length,
        itemBuilder: (context, index) {
          final user = _accounts[index];
          final bool isDefaultIssuer = (user.did == "3Ee4zUBmdh2NPz8iv8MtmV");
          final Color roleColor = _getRoleColor(user.role);

          return Container(
            margin: EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 10,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () async {
                  await SecureStorageService.setSelectedAccount(user.did);
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (_) => LoginScreen(user: user)),
                  );
                },
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Row(
                    children: [
                      // أيقونة الدور
                      Container(
                        width: 55,
                        height: 55,
                        decoration: BoxDecoration(
                          color: roleColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: Icon(
                          _getRoleIcon(user.role),
                          size: 30,
                          color: roleColor,
                        ),
                      ),
                      SizedBox(width: 16),
                      // معلومات الحساب
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  user.name,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                if (isDefaultIssuer) ...[
                                  SizedBox(width: 8),
                                  Container(
                                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Colors.blue,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      'افتراضي',
                                      style: TextStyle(color: Colors.white, fontSize: 10),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            SizedBox(height: 4),
                            Row(
                              children: [
                                Container(
                                  padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: roleColor.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    _getRoleName(user.role),
                                    style: TextStyle(fontSize: 10, color: roleColor),
                                  ),
                                ),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    user.did.length > 30 ? '${user.did.substring(0, 30)}...' : user.did,
                                    style: TextStyle(fontSize: 10, color: Colors.grey[500]),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      // أزرار التحكم
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (!isDefaultIssuer)
                            Container(
                              decoration: BoxDecoration(
                                color: Colors.red[50],
                                borderRadius: BorderRadius.circular(30),
                              ),
                              child: IconButton(
                                icon: Icon(Icons.delete_outline, size: 20, color: Colors.red[400]),
                                onPressed: () => _deleteAccount(user),
                              ),
                            ),
                          SizedBox(width: 8),
                          Container(
                            decoration: BoxDecoration(
                              color: roleColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(30),
                            ),
                            child: IconButton(
                              icon: Icon(Icons.arrow_forward_ios, size: 18, color: roleColor),
                              onPressed: () async {
                                await SecureStorageService.setSelectedAccount(user.did);
                                Navigator.pushReplacement(
                                  context,
                                  MaterialPageRoute(builder: (_) => LoginScreen(user: user)),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}