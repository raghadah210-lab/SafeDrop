import 'dart:convert';
import 'package:flutter/material.dart';
import '../models/user.dart';
import '../services/api_service.dart';
import '../services/secure_storage_service.dart';
import 'accounts_screen.dart';

class VerifierDashboard extends StatefulWidget {
  final User user;
  VerifierDashboard({required this.user});

  @override
  _VerifierDashboardState createState() => _VerifierDashboardState();
}

class _VerifierDashboardState extends State<VerifierDashboard>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<Map<String, dynamic>> _shipments = []; // الشحنات المخصصة
  List<Map<String, dynamic>> _logs = [];
  bool _isLoading = true;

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
    await _loadShipments();
    await _loadLogs();
    setState(() => _isLoading = false);
  }

  Future<void> _loadShipments() async {
    print("📦 _loadShipments called for DID: ${widget.user.did}");

    final shipmentsStr = await SecureStorageService.getVerificationRequests(widget.user.did);
    print("📦 Shipments string: ${shipmentsStr != null ? shipmentsStr.substring(0, shipmentsStr.length > 100 ? 100 : shipmentsStr.length) : 'null'}");

    if (shipmentsStr != null && shipmentsStr.isNotEmpty) {
      final List<dynamic> shipments = jsonDecode(shipmentsStr);
      // ✅ عكس الترتيب ليظهر الأحدث أولاً
      final reversedShipments = shipments.reversed.toList();
      print("📦 Loaded ${reversedShipments.length} shipments (newest first)");
      setState(() {
        _shipments = reversedShipments.map((s) => Map<String, dynamic>.from(s)).toList();
      });
    } else {
      print("📦 No shipments found");
      setState(() {
        _shipments = [];
      });
    }
  }

  Future<void> _requestVerification(Map<String, dynamic> shipment) async {
    setState(() => _isLoading = true);

    final holderToken = await SecureStorageService.getAccount(shipment['holder_did'])
        .then((user) => user?.walletToken);

    if (holderToken == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('❌ لم يتم العثور على توكن Holder')),
      );
      setState(() => _isLoading = false);
      return;
    }

    final result = await ApiService.requestVerification(
      verifierDid: widget.user.did,
      shippingName: shipment['shipping_name'],
      holderDid: shipment['holder_did'],
      holderToken: holderToken,
    );

    if (result['status'] == 'success') {
      // حفظ الطلب محلياً لـ Holder
      final requestData = {
        'request_id': result['data']['request_id'],
        'verifier_did': widget.user.did,
        'holder_did': shipment['holder_did'],
        'shipping_name': shipment['shipping_name'],
        'identity_hash': shipment['holder_identity_hash'],
        'pres_ex_id': result['data']['pres_ex_id'],
        'thread_id': result['data']['thread_id'],
        'status': 'pending',
        'timestamp': DateTime.now().toIso8601String(),
      };

      await SecureStorageService.addVerificationRequestForHolder(
          shipment['holder_did'],
          requestData
      );

      // تحديث حالة الشحنة
      shipment['status'] = 'pending';
      await _saveShipments();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('✅ تم إرسال طلب التحقق إلى Holder')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('❌ فشل إرسال الطلب: ${result['message']}')),
      );
    }

    setState(() => _isLoading = false);
  }

  Future<void> _saveShipments() async {
    final shipmentsJson = jsonEncode(_shipments);
    await SecureStorageService.saveVerificationRequests(widget.user.did, shipmentsJson);
  }

  Future<void> _logout() async {
    await SecureStorageService.setSelectedAccount('');
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => AccountsScreen()),
    );
  }

  String _safeSubstring(String? text, int start, int end) {
    if (text == null || text.isEmpty) return '';
    if (start >= text.length) return text;
    if (end > text.length) return text;
    return text.substring(start, end);
  }

  Future<void> _saveLog(Map<String, dynamic> log) async {
    print("📝 _saveLog called");

    // ✅ إضافة إلى بداية القائمة (الأحدث أولاً)
    _logs.insert(0, log);
    print("📝 _logs length: ${_logs.length}");

    // حفظ في التخزين الآمن
    final logsJson = jsonEncode(_logs);
    await SecureStorageService.saveVerificationLogs(widget.user.did, logsJson);

    setState(() {});
  }

  Future<void> _loadLogs() async {
    print("📋 Loading logs...");
    final logs = await SecureStorageService.getVerificationLogsForVerifier(widget.user.did);
    // ✅ عكس الترتيب ليظهر الأحدث أولاً
    final reversedLogs = logs.reversed.toList();
    setState(() {
      _logs = reversedLogs;
    });
    print("📋 Loaded ${_logs.length} logs (newest first)");
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Verifier Dashboard - ${widget.user.name}'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'الشحنات', icon: Icon(Icons.local_shipping)),
            Tab(text: 'سجل التحقق', icon: Icon(Icons.history)),
          ],
          labelColor: Colors.black,
          unselectedLabelColor: Colors.black,
          indicatorColor: Colors.black,
          labelStyle: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          unselectedLabelStyle: TextStyle(fontSize: 14),
        ),
        actions: [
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
            // تبويب الشحنات المخصصة
            _buildShipmentsTab(),
            // تبويب سجل التحقق
            _buildLogsTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildShipmentsTab() {
    return SingleChildScrollView(
      physics: AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // معلومات المستخدم
          Card(
            color: Colors.orange[50],
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.verified_user, color: Colors.orange),
                      SizedBox(width: 8),
                      Text('معلومات المندوب', style: TextStyle(fontWeight: FontWeight.bold)),
                    ],
                  ),
                  SizedBox(height: 8),
                  Text('DID: ${_safeSubstring(widget.user.did, 0, 40)}...', style: TextStyle(fontSize: 12)),
                  Text('الاسم: ${widget.user.name}', style: TextStyle(fontSize: 12)),
                ],
              ),
            ),
          ),
          SizedBox(height: 16),

          // الشحنات المخصصة
          Text('📦 الشحنات المخصصة (${_shipments.length})', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          SizedBox(height: 8),
          _shipments.isEmpty
              ? Card(
            child: Padding(
              padding: const EdgeInsets.all(32.0),
              child: Column(
                children: [
                  Icon(Icons.inbox, size: 50, color: Colors.grey),
                  SizedBox(height: 8),
                  Text('لا توجد شحنات مخصصة', style: TextStyle(color: Colors.grey)),
                ],
              ),
            ),
          )
              : ListView.builder(
            shrinkWrap: true,
            physics: NeverScrollableScrollPhysics(),
            itemCount: _shipments.length,
            itemBuilder: (context, index) {
              final shipment = _shipments[index];
              final bool isPending = shipment['status'] != 'completed';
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
                            child: Icon(Icons.local_shipping, color: Colors.orange),
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  shipment['shipping_name'] ?? 'غير معروف',
                                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                ),
                                Text(
                                  'نوع: ${shipment['shipping_type'] ?? 'غير محدد'}',
                                  style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: isPending ? Colors.green[100] : Colors.grey[200],
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              isPending ? 'معلقة' : 'مكتملة',
                              style: TextStyle(
                                fontSize: 10,
                                color: isPending ? Colors.green[800] : Colors.grey[700],
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 12),
                      Text('المستلم: ${_safeSubstring(shipment['holder_did'] ?? '', 0, 30)}...', style: TextStyle(fontSize: 11, color: Colors.grey[600])),
                      SizedBox(height: 12),
                      if (isPending)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            ElevatedButton.icon(
                              onPressed: () => _requestVerification(shipment),
                              icon: Icon(Icons.send, size: 18),
                              label: Text('طلب تحقق'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.blue,
                                foregroundColor: Colors.white,
                              ),
                            ),
                          ],
                        )
                      else
                        Chip(
                          label: Text('تم التحقق'),
                          backgroundColor: Colors.green[100],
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

  Widget _buildLogsTab() {
    return SingleChildScrollView(
      physics: AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // سجل التحقق
          Row(
            children: [
              Icon(Icons.history, color: Colors.blue),
              SizedBox(width: 8),
              Text('سجل التحقق (${_logs.length})', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ],
          ),
          SizedBox(height: 8),
          _logs.isEmpty
              ? Card(
            child: Padding(
              padding: const EdgeInsets.all(32.0),
              child: Column(
                children: [
                  Icon(Icons.history, size: 50, color: Colors.grey),
                  SizedBox(height: 8),
                  Text('لا يوجد سجل تحقق بعد', style: TextStyle(color: Colors.grey)),
                ],
              ),
            ),
          )
              : ListView.builder(
            shrinkWrap: true,
            physics: NeverScrollableScrollPhysics(),
            itemCount: _logs.length,
            itemBuilder: (context, index) {
              final log = _logs[index];
              return Card(
                margin: EdgeInsets.only(bottom: 8),
                elevation: 1,
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: log['result'] == 'success' ? Colors.green[100] : Colors.red[100],
                    child: Icon(
                      log['result'] == 'success' ? Icons.check : Icons.close,
                      size: 20,
                      color: log['result'] == 'success' ? Colors.green : Colors.red,
                    ),
                  ),
                  title: Text(
                    log['shipping_name'] ?? 'غير معروف',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('المستلم: ${_safeSubstring(log['holder_did'] ?? '', 0, 30)}...'),
                      Text(
                        log['timestamp'] != null
                            ? DateTime.parse(log['timestamp']).toString().substring(0, 16)
                            : '',
                        style: TextStyle(fontSize: 10, color: Colors.grey),
                      ),
                    ],
                  ),
                  trailing: Container(
                    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: log['result'] == 'success' ? Colors.green[100] : Colors.red[100],
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      log['result'] == 'success' ? '✅ نجاح' : '❌ فشل',
                      style: TextStyle(
                        color: log['result'] == 'success' ? Colors.green[800] : Colors.red[800],
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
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