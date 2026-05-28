import 'dart:convert';
import 'package:flutter/material.dart';
import '../models/user.dart';
import '../services/api_service.dart';
import '../services/secure_storage_service.dart';
import 'accounts_screen.dart';

class HolderDashboard extends StatefulWidget {
  final User user;
  HolderDashboard({required this.user});

  @override
  _HolderDashboardState createState() => _HolderDashboardState();
}

class _HolderDashboardState extends State<HolderDashboard>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<dynamic> _credentials = [];
  List<Map<String, dynamic>> _verificationRequests = [];
  bool _hasConnection = false;
  bool _isLoading = true;
  bool _showFullData = false;

  // دالة مساعدة لقص النص بأمان
  String _safeSubstring(String? text, int start, int end) {
    if (text == null || text.isEmpty) return '';
    if (start >= text.length) return text;
    if (end > text.length) return text;
    return text.substring(start, end);
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    await _loadCredentials();
    await _loadVerificationRequests();
    setState(() => _isLoading = false);
  }

  Future<void> _loadCredentials() async {
    final result = await ApiService.getCredentials(
      holderDid: widget.user.did,
    );
    if (result['status'] == 'success') {
      // ✅ عكس الترتيب ليظهر الأحدث أولاً
      final reversedCredentials = result['credentials'].reversed.toList();
      setState(() {
        _credentials = reversedCredentials;
      });

      print("📜 Credentials in wallet: ${_credentials.length}");
      for (var cred in _credentials) {
        print("  - ${cred['attrs']?['shipping_name']}");
      }

      await SecureStorageService.saveCredentials(
        widget.user.did,
        jsonEncode(result['credentials']),
      );
    } else {
      print("❌ Failed to load credentials: ${result['message']}");
    }
  }

  Future<void> _loadVerificationRequests() async {
    try {
      // ✅ قراءة الطلبات من التخزين المحلي
      final requests = await SecureStorageService.getVerificationRequestsForHolder(widget.user.did);

      // ✅ عكس الترتيب ليظهر الأحدث أولاً
      final reversedRequests = requests.reversed.toList();

      setState(() {
        _verificationRequests = reversedRequests;
      });

      print("📬 Loaded ${_verificationRequests.length} verification requests from local storage (newest first)");
      for (var req in _verificationRequests) {
        print("  - Shipping: ${req['shipping_name']}");
      }
    } catch (e) {
      print("❌ Error loading verification requests: $e");
      setState(() {
        _verificationRequests = [];
      });
    }
  }

  Future<void> _acceptInvitation() async {
    final result = await ApiService.acceptInvitation(
      holderDid: widget.user.did,
    );
    if (result['status'] == 'success') {
      setState(() => _hasConnection = true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('✅ تم الاتصال بـ Issuer بنجاح')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('❌ فشل الاتصال: ${result['message']}')),
      );
    }
  }

  Future<void> _respondToRequest(Map<String, dynamic> request, String response) async {
    if (response == 'reject') {
      final result = await ApiService.respondVerification(
        requestId: request['request_id'],
        response: response,
        holderDid: widget.user.did,
        shippingName: request['shipping_name'],
        identityHash: widget.user.identityHash!,
      );
      if (result['status'] == 'success') {
        await SecureStorageService.removeVerificationRequestForHolder(widget.user.did, request['request_id']);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تم رفض طلب التحقق')),
        );
        _loadVerificationRequests();
      }
      return;
    }

    setState(() => _isLoading = true);

    // الحصول على طلبات الإثبات من ACA-Py
    final recordsResult = await ApiService.getPresentationRecords(
      holderDid: widget.user.did,
    );

    if (recordsResult['status'] == 'success') {
      final records = recordsResult['records'] ?? [];

      String holderPresExId = '';
      for (var record in records) {
        if (record['thread_id'] == request['thread_id']) {
          holderPresExId = record['pres_ex_id'];
          break;
        }
      }

      if (holderPresExId.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('❌ لم يتم العثور على طلب الإثبات')),
        );
        setState(() => _isLoading = false);
        return;
      }

      // إرسال الإثبات
      final result = await ApiService.respondVerificationWithPresExId(
        requestId: request['request_id'],
        response: response,
        holderDid: widget.user.did,
        shippingName: request['shipping_name'],
        identityHash: request['identity_hash'] ?? widget.user.identityHash!,
        presExId: holderPresExId,
        threadId: request['thread_id'],
      );

      if (result['status'] == 'success' && result['accepted'] == true) {
        final proof = result['proof'];
        final verifierDid = request['verifier_did'];

        print("📤 Sending proof to verifier: $verifierDid");
        print("📤 Proof: $proof");

        final verifyResult = await ApiService.verifyProof(
          proof: proof,
          verifierDid: verifierDid,
          presExId: '',
          realHolderHash: widget.user.identityHash,
        );

        print("📊 Verification result: ${verifyResult['verified']}");

        final logEntry = {
          'shipping_name': request['shipping_name'],
          'holder_did': widget.user.did,
          'result': verifyResult['verified'] == true ? 'success' : 'failed',
          'timestamp': DateTime.now().toIso8601String(),
        };

        await SecureStorageService.addVerificationLogForVerifier(
            verifierDid,
            logEntry
        );

        await SecureStorageService.removeVerificationRequestForHolder(widget.user.did, request['request_id']);

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('✅ تم قبول الطلب وإرسال الإثبات إلى المندوب')),
        );
        _loadVerificationRequests();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(result['message'] ?? 'حدث خطأ')),
        );
      }
    }

    setState(() => _isLoading = false);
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
        title: Text('Holder Dashboard - ${widget.user.name}'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'شهاداتي', icon: Icon(Icons.assignment)),
            Tab(text: 'طلبات التحقق', icon: Icon(Icons.message)),
          ],
          labelColor: Colors.black,
          unselectedLabelColor: Colors.black,
          indicatorColor: Colors.black,
          labelStyle: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          unselectedLabelStyle: TextStyle(fontSize: 14),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.visibility),
            onPressed: () => setState(() => _showFullData = !_showFullData),
            tooltip: 'إظهار/إخفاء البيانات الكاملة',
          ),
          IconButton(
            icon: Icon(Icons.logout),
            onPressed: _logout,
          ),
        ],
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator())
          : RefreshIndicator(
        onRefresh: _loadData,
        child: TabBarView(
          controller: _tabController,
          children: [
            // تبويب شهاداتي
            _buildCredentialsTab(),
            // تبويب طلبات التحقق
            _buildRequestsTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildCredentialsTab() {
    return SingleChildScrollView(
      physics: AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // بطاقة معلومات المستخدم
          Card(
            color: Colors.blue[50],
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.account_circle, color: Colors.blue),
                      SizedBox(width: 8),
                      Text('معلومات المستخدم', style: TextStyle(fontWeight: FontWeight.bold)),
                    ],
                  ),
                  SizedBox(height: 8),
                  Text('DID: ${widget.user.did}', style: TextStyle(fontSize: 12)),
                  SizedBox(height: 4),
                  if (!_showFullData)
                    Text(
                      'هاش الهوية: ${_safeSubstring(widget.user.identityHash, 0, 30)}${(widget.user.identityHash?.length ?? 0) > 30 ? '...' : ''}',
                      style: TextStyle(fontSize: 12),
                    )
                  else
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('هاش الهوية (كامل):', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                        Container(
                          padding: EdgeInsets.all(8),
                          margin: EdgeInsets.only(top: 4),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.grey[300]!),
                          ),
                          child: SelectableText(
                            widget.user.identityHash ?? 'لا يوجد',
                            style: TextStyle(fontSize: 10),
                          ),
                        ),
                        SizedBox(height: 8),
                        Text('التوكن (Wallet Token):', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                        Container(
                          padding: EdgeInsets.all(8),
                          margin: EdgeInsets.only(top: 4),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.grey[300]!),
                          ),
                          child: SelectableText(
                            widget.user.walletToken ?? 'لا يوجد',
                            style: TextStyle(fontSize: 8),
                          ),
                        ),
                      ],
                    ),
                  if (_showFullData) ...[
                    SizedBox(height: 4),
                    Text('Wallet ID: ${widget.user.walletId ?? 'لا يوجد'}', style: TextStyle(fontSize: 10, color: Colors.grey[600])),
                  ],
                ],
              ),
            ),
          ),
          SizedBox(height: 16),

          // بطاقة الاتصال بـ Issuer
          Card(
            color: _hasConnection ? Colors.green[50] : Colors.blue[50],
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  Text('الاتصال بـ Issuer', style: TextStyle(fontWeight: FontWeight.bold)),
                  SizedBox(height: 8),
                  Text('Issuer DID: 3Ee4zUBmdh2NPz8iv8MtmV'),
                  SizedBox(height: 16),
                  if (!_hasConnection)
                    ElevatedButton(
                      onPressed: _acceptInvitation,
                      child: Text('قبول الدعوة والاتصال بـ Issuer'),
                    )
                  else
                    Text('✅ الاتصال مع Issuer قائم ومكتمل', style: TextStyle(color: Colors.green)),
                ],
              ),
            ),
          ),
          SizedBox(height: 16),

          // قائمة الشهادات
          Text('📜 شهاداتي (${_credentials.length})', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          SizedBox(height: 8),
          _credentials.isEmpty
              ? Card(child: Padding(padding: EdgeInsets.all(16), child: Text('لا توجد شهادات بعد')))
              : ListView.builder(
            shrinkWrap: true,
            physics: NeverScrollableScrollPhysics(),
            itemCount: _credentials.length,
            itemBuilder: (BuildContext context, int index) {
              final cred = _credentials[index];
              final attrs = cred['attrs'] ?? {};
              final identityHash = attrs['identity_hash'] ?? '';
              final referent = cred['referent'] ?? '';

              return Card(
                margin: EdgeInsets.only(bottom: 8),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('📦 اسم الشحنة: ${attrs['shipping_name'] ?? ''}', style: TextStyle(fontWeight: FontWeight.bold)),
                      SizedBox(height: 4),
                      Text('📦 نوع الشحنة: ${attrs['shipping_type'] ?? ''}'),
                      SizedBox(height: 4),
                      if (!_showFullData)
                        Text(
                          '🔑 هاش الهوية: ${_safeSubstring(identityHash, 0, 30)}${identityHash.length > 30 ? '...' : ''}',
                          style: TextStyle(fontSize: 10),
                        )
                      else
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('🔑 هاش الهوية (كامل):', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                            Container(
                              padding: EdgeInsets.all(6),
                              margin: EdgeInsets.only(top: 4),
                              decoration: BoxDecoration(
                                color: Colors.grey[100],
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: SelectableText(
                                identityHash.isEmpty ? 'لا يوجد' : identityHash,
                                style: TextStyle(fontSize: 8),
                              ),
                            ),
                          ],
                        ),
                      SizedBox(height: 4),
                      Text(
                        '📅 ID: ${_safeSubstring(referent, 0, 20)}${referent.length > 20 ? '...' : ''}',
                        style: TextStyle(fontSize: 10, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildRequestsTab() {
    return SingleChildScrollView(
      physics: AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // بطاقة معلومات المستخدم (مكررة للاتساق)
          Card(
            color: Colors.blue[50],
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.account_circle, color: Colors.blue),
                      SizedBox(width: 8),
                      Text('معلومات المستخدم', style: TextStyle(fontWeight: FontWeight.bold)),
                    ],
                  ),
                  SizedBox(height: 8),
                  Text('DID: ${widget.user.did}', style: TextStyle(fontSize: 12)),
                ],
              ),
            ),
          ),
          SizedBox(height: 16),

          // طلبات التحقق
          Row(
            children: [
              Icon(Icons.message, color: Colors.orange),
              SizedBox(width: 8),
              Text('طلبات التحقق (${_verificationRequests.length})', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ],
          ),
          SizedBox(height: 8),
          _verificationRequests.isEmpty
              ? Card(
            child: Padding(
              padding: const EdgeInsets.all(32.0),
              child: Column(
                children: [
                  Icon(Icons.inbox, size: 50, color: Colors.grey),
                  SizedBox(height: 8),
                  Text('لا توجد طلبات تحقق', style: TextStyle(color: Colors.grey)),
                ],
              ),
            ),
          )
              : ListView.builder(
            shrinkWrap: true,
            physics: NeverScrollableScrollPhysics(),
            itemCount: _verificationRequests.length,
            itemBuilder: (BuildContext context, int index) {
              final req = _verificationRequests[index];
              final verifierDid = req['verifier_did'] ?? '';

              return Card(
                margin: EdgeInsets.only(bottom: 12),
                elevation: 2,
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
                              color: Colors.orange[100],
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(Icons.verified_user, color: Colors.orange),
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'طلب تحقق',
                                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                ),
                                Text(
                                  'رقم الشحنة: ${req['shipping_name'] ?? ''}',
                                  style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.orange[100],
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              'معلق',
                              style: TextStyle(fontSize: 10, color: Colors.orange[800]),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 12),
                      Text('المندوب: ${_safeSubstring(verifierDid, 0, 30)}${verifierDid.length > 30 ? '...' : ''}', style: TextStyle(fontSize: 11, color: Colors.grey[600])),
                      SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          ElevatedButton.icon(
                            onPressed: () => _respondToRequest(req, 'accept'),
                            icon: Icon(Icons.check, size: 18),
                            label: Text('قبول'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green,
                              foregroundColor: Colors.white,
                            ),
                          ),
                          SizedBox(width: 12),
                          ElevatedButton.icon(
                            onPressed: () => _respondToRequest(req, 'reject'),
                            icon: Icon(Icons.close, size: 18),
                            label: Text('رفض'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}