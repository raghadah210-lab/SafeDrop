import 'dart:convert';
import 'package:flutter/material.dart';
import '../models/user.dart';
import '../services/api_service.dart';
import '../services/secure_storage_service.dart';
import 'accounts_screen.dart';

class IssuerDashboard extends StatefulWidget {
  final User user;
  IssuerDashboard({required this.user});

  @override
  _IssuerDashboardState createState() => _IssuerDashboardState();
}

class _IssuerDashboardState extends State<IssuerDashboard> {
  Map<String, dynamic>? _issuerData;
  bool _isLoading = true;
  bool _isIssuing = false;

  final TextEditingController _holderDidController = TextEditingController();
  final TextEditingController _holderNameController = TextEditingController();
  final TextEditingController _holderIdentityHashController = TextEditingController();
  final TextEditingController _verifierDidController = TextEditingController();
  final TextEditingController _shippingNameController = TextEditingController();
  final TextEditingController _shippingTypeController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _holderDidController.dispose();
    _holderNameController.dispose();
    _holderIdentityHashController.dispose();
    _verifierDidController.dispose();
    _shippingNameController.dispose();
    _shippingTypeController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    final result = await ApiService.getIssuerData();
    if (result['status'] == 'success') {
      setState(() {
        _issuerData = result['issuer_data'];
        _isLoading = false;
      });
    } else {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _issueCredential() async {
    if (_holderDidController.text.isEmpty ||
        _holderNameController.text.isEmpty ||
        _holderIdentityHashController.text.isEmpty ||
        _verifierDidController.text.isEmpty ||
        _shippingNameController.text.isEmpty ||
        _shippingTypeController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('الرجاء ملء جميع الحقول')),
      );
      return;
    }

    setState(() => _isIssuing = true);

    final result = await ApiService.issueCredential(
      holderDid: _holderDidController.text.trim(),
      holderIdentityHash: _holderIdentityHashController.text.trim(),
      verifierDid: _verifierDidController.text.trim(),
      shippingName: _shippingNameController.text.trim(),
      shippingType: _shippingTypeController.text.trim(),
      issuerIdentityHash: _holderIdentityHashController.text.trim(),
    );

    print("📦 Issue credential result: ${result['status']}");
    print("📦 Shipment data: ${result['shipment']}");

    if (result['status'] == 'success') {
      // ✅ إرسال الشحنة إلى Verifier
      if (result['shipment'] != null) {
        print("📤 Sending shipment to Verifier: ${_verifierDidController.text}");

        final addResult = await ApiService.addShipmentToVerifier(
          verifierDid: _verifierDidController.text.trim(),
          holderDid: _holderDidController.text.trim(),
          shippingName: _shippingNameController.text.trim(),
          shippingType: _shippingTypeController.text.trim(),
          holderIdentityHash: _holderIdentityHashController.text.trim(),
        );

        print("📤 Add shipment result: ${addResult['status']}");

        if (addResult['status'] == 'success') {
          print("✅ Shipment added to Verifier successfully");
        } else {
          print("❌ Failed to add shipment to Verifier: ${addResult['message']}");
        }
      } else {
        print("❌ No shipment data in result");
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('✅ تم إصدار الشهادة بنجاح! ID: ${result['credential_id'].substring(0, 20)}...')),
      );
      _holderDidController.clear();
      _holderNameController.clear();
      _holderIdentityHashController.clear();
      _verifierDidController.clear();
      _shippingNameController.clear();
      _shippingTypeController.clear();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('❌ فشل إصدار الشهادة: ${result['message']}')),
      );
    }

    setState(() => _isIssuing = false);
  }

  Future<void> _logout() async {
    await SecureStorageService.setSelectedAccount('');
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => AccountsScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Issuer Dashboard - ${widget.user.name}'),
        actions: [
          IconButton(
            icon: Icon(Icons.logout),
            onPressed: _logout,
          ),
        ],
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ✅ بطاقة بيانات Issuer
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              color: Colors.blue[50],
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: Colors.blue,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(Icons.business, color: Colors.white),
                        ),
                        SizedBox(width: 12),
                        Text(
                          'بيانات Issuer',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.blue[800],
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 16),
                    _buildInfoRow('DID:', _issuerData?['did'] ?? widget.user.did),
                    SizedBox(height: 8),
                    _buildInfoRow('Schema ID:', _issuerData?['schema_id'] ?? '', isSmall: true),
                    SizedBox(height: 8),
                    _buildInfoRow('Cred Def ID:', _issuerData?['cred_def_id'] ?? '', isSmall: true),
                    SizedBox(height: 16),
                    Container(
                      padding: EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.green[50],
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.check_circle, color: Colors.green, size: 20),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'هذا الحساب مرتبط بـ BCovrin Ledger',
                              style: TextStyle(fontSize: 12, color: Colors.green[800]),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: 20),

            // ✅ بطاقة إصدار شهادة جديدة
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: Colors.green,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(Icons.assignment_add, color: Colors.white),
                        ),
                        SizedBox(width: 12),
                        Text(
                          'إصدار شهادة جديدة',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.green[800],
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 20),
                    _buildTextField(
                      controller: _holderDidController,
                      label: 'DID المستلم (Holder)',
                      icon: Icons.person,
                    ),
                    SizedBox(height: 12),
                    _buildTextField(
                      controller: _holderNameController,
                      label: 'اسم المستلم',
                      icon: Icons.badge,
                    ),
                    SizedBox(height: 12),
                    _buildTextField(
                      controller: _holderIdentityHashController,
                      label: 'هاش الهوية',
                      hint: 'اتركه فارغاً لاستخدام هاش Holder الحقيقي',
                      icon: Icons.fingerprint,
                    ),
                    SizedBox(height: 12),
                    _buildTextField(
                      controller: _verifierDidController,
                      label: 'DID المندوب (Verifier)',
                      icon: Icons.verified_user,
                    ),
                    SizedBox(height: 12),
                    _buildTextField(
                      controller: _shippingNameController,
                      label: 'اسم الشحنة',
                      icon: Icons.local_shipping,
                    ),
                    SizedBox(height: 12),
                    _buildTextField(
                      controller: _shippingTypeController,
                      label: 'نوع الشحنة',
                      icon: Icons.category,
                    ),
                    SizedBox(height: 24),
                    _isIssuing
                        ? Center(child: CircularProgressIndicator())
                        : SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton.icon(
                        onPressed: _issueCredential,
                        icon: Icon(Icons.send),
                        label: Text('إصدار الشهادة'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, {bool isSmall = false}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: isSmall ? 11 : 13,
            color: Colors.grey[700],
          ),
        ),
        SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontSize: isSmall ? 11 : 13,
              fontFamily: isSmall ? 'monospace' : null,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    String? hint,
    IconData? icon,
  }) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.multiline,
      maxLines: null,
      enableInteractiveSelection: true,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: icon != null ? Icon(icon, size: 20) : null,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
    );
  }
}