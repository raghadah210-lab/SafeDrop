import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../models/user.dart';

class SecureStorageService {
  static final FlutterSecureStorage _storage = FlutterSecureStorage();

  static const String _keyAccounts = 'user_accounts';
  static const String _keySelectedAccount = 'selected_account';
  static const String _keyCredentials = 'credentials_';
  static const String _keyVerificationRequests = 'verification_requests_';
  // استبدل هذه الثوابت:
  static const String _keyVerificationLogs = 'verification_logs_';

// وعند استخدامها، قم بتنظيف الـ DID من الأحرف غير المسموحة
  static String _sanitizeDid(String did) {
    // استبدال : و . و / بـ _
    return did.replaceAll(':', '_').replaceAll('.', '_').replaceAll('/', '_');
  }

  Future<void> init() async {
    // تهيئة التخزين
  }

  // ============================================================
  // إدارة الحسابات
  // ============================================================

  // حفظ حساب جديد
  static Future<void> saveAccount(User user) async {
    final accounts = await getAccounts();
    accounts[user.did] = user.toJson();
    final jsonString = jsonEncode(accounts);
    await _storage.write(key: _keyAccounts, value: jsonString);
    print("📱 Account saved: ${user.did}, token exists: ${user.walletToken != null}");
  }

  // الحصول على جميع الحسابات
  static Future<Map<String, dynamic>> getAccounts() async {
    final accountsStr = await _storage.read(key: _keyAccounts);
    if (accountsStr == null) return {};
    return jsonDecode(accountsStr);
  }

  // الحصول على حساب معين
  static Future<User?> getAccount(String did) async {
    print("🔍 getAccount called for DID: $did");

    final accounts = await getAccounts();
    print("📱 Available accounts: ${accounts.keys}");

    if (!accounts.containsKey(did)) {
      print("❌ DID not found in accounts");
      return null;
    }

    print("✅ DID found in accounts");
    final user = User.fromJson(accounts[did]);
    print("✅ User name: ${user.name}");
    print("✅ Wallet token exists: ${user.walletToken != null}");

    return user;
  }

  // الحصول على جميع الحسابات كـ List
  static Future<List<User>> getAllUsers() async {
    final accounts = await getAccounts();
    return accounts.values.map((json) => User.fromJson(json)).toList();
  }

  // حذف حساب
  static Future<void> deleteAccount(String did) async {
    final accounts = await getAccounts();
    accounts.remove(did);
    await _storage.write(key: _keyAccounts, value: jsonEncode(accounts));
  }

  // حفظ الحساب المختار حالياً
  static Future<void> setSelectedAccount(String did) async {
    await _storage.write(key: _keySelectedAccount, value: did);
  }

  // الحصول على الحساب المختار
  static Future<String?> getSelectedAccount() async {
    return await _storage.read(key: _keySelectedAccount);
  }

  // ============================================================
  // إدارة الشهادات
  // ============================================================

  // تعديل saveCredentials
  static Future<void> saveCredentials(String did, String credentialsJson) async {
    final sanitizedDid = _sanitizeDid(did);
    await _storage.write(key: '${_keyCredentials}${sanitizedDid}', value: credentialsJson);
  }

// تعديل getCredentials
  static Future<String?> getCredentials(String did) async {
    final sanitizedDid = _sanitizeDid(did);
    return await _storage.read(key: '${_keyCredentials}${sanitizedDid}');
  }

  // ============================================================
  // إدارة طلبات التحقق (لـ Verifier)
  // ============================================================

// تعديل saveVerificationRequests
  static Future<void> saveVerificationRequests(String did, String requestsJson) async {
    final sanitizedDid = _sanitizeDid(did);
    final key = '${_keyVerificationRequests}${sanitizedDid}';
    await _storage.write(key: key, value: requestsJson);
    print("✅ Verification requests saved for DID: $did (key: $key)");
  }

// تعديل getVerificationRequests
  static Future<String?> getVerificationRequests(String did) async {
    final sanitizedDid = _sanitizeDid(did);
    final key = '${_keyVerificationRequests}${sanitizedDid}';
    final result = await _storage.read(key: key);
    print("📱 Retrieved verification requests for DID: $did, exists: ${result != null}");
    return result;
  }



  // ============================================================
  // إدارة سجل التحقق (لـ Verifier)
  // ============================================================

  static Future<void> saveVerificationLogs(String did, String logsJson) async {
    final sanitizedDid = _sanitizeDid(did);
    final key = '${_keyVerificationLogs}${sanitizedDid}';
    print("📀 saveVerificationLogs: key=$key, length=${logsJson.length}");
    await _storage.write(key: key, value: logsJson);
    print("📀 saveVerificationLogs: written successfully");
  }




  static Future<String?> getVerificationLogs(String did) async {
    final sanitizedDid = _sanitizeDid(did);
    final key = '${_keyVerificationLogs}${sanitizedDid}';
    final result = await _storage.read(key: key);
    print("📀 getVerificationLogs: key=$key, exists=${result != null}, length=${result?.length ?? 0}");
    return result;
  }

  // ============================================================
  // حذف جميع البيانات
  // ============================================================

  // حذف جميع البيانات (تسجيل خروج)
  static Future<void> clearAll() async {
    await _storage.deleteAll();
  }



  // أضف إلى SecureStorageService
  static Future<void> printAllAccounts() async {
    final accounts = await getAccounts();
    print("=" * 50);
    print("📱 All stored accounts (${accounts.length}):");
    accounts.forEach((did, data) {
      print("  - DID: $did");
      print("    Name: ${data['name']}");
      print("    Role: ${data['role']}");
      print("    Token exists: ${data['wallet_token'] != null}");
      print("  ---");
    });
    print("=" * 50);
  }


  // إضافة طلب تحقق لـ Holder
  static Future<void> addVerificationRequestForHolder(String holderDid, Map<String, dynamic> request) async {
    final key = '${_keyVerificationRequests}$holderDid';
    final existingStr = await _storage.read(key: key);
    List<dynamic> requests = [];
    if (existingStr != null && existingStr.isNotEmpty) {
      requests = jsonDecode(existingStr);
    }
    requests.add(request);
    await _storage.write(key: key, value: jsonEncode(requests));
    print("✅ Verification request added for holder: $holderDid");
  }

// الحصول على طلبات التحقق لـ Holder
  static Future<List<Map<String, dynamic>>> getVerificationRequestsForHolder(String holderDid) async {
    final key = '${_keyVerificationRequests}$holderDid';
    final existingStr = await _storage.read(key: key);
    if (existingStr == null || existingStr.isEmpty) {
      return [];
    }
    return List<Map<String, dynamic>>.from(jsonDecode(existingStr));
  }

// حذف طلب تحقق (بعد الرد عليه)
  static Future<void> removeVerificationRequestForHolder(String holderDid, String requestId) async {
    final requests = await getVerificationRequestsForHolder(holderDid);
    final updated = requests.where((r) => r['request_id'] != requestId).toList();
    final key = '${_keyVerificationRequests}$holderDid';
    await _storage.write(key: key, value: jsonEncode(updated));
  }

// إضافة سجل تحقق لـ Verifier
  static Future<void> addVerificationLogForVerifier(String verifierDid, Map<String, dynamic> log) async {
    final sanitizedDid = _sanitizeDid(verifierDid);
    final key = '${_keyVerificationLogs}${sanitizedDid}';

    // الحصول على السجلات الحالية
    final existingStr = await _storage.read(key: key);
    List<dynamic> logs = [];
    if (existingStr != null && existingStr.isNotEmpty) {
      logs = jsonDecode(existingStr);
    }

    // إضافة السجل الجديد
    logs.insert(0, log);

    // حفظ السجلات
    await _storage.write(key: key, value: jsonEncode(logs));
    print("✅ Verification log added for verifier: $verifierDid, total logs: ${logs.length}");
  }

// الحصول على سجلات التحقق لـ Verifier
  static Future<List<Map<String, dynamic>>> getVerificationLogsForVerifier(String verifierDid) async {
    final sanitizedDid = _sanitizeDid(verifierDid);
    final key = '${_keyVerificationLogs}${sanitizedDid}';
    final existingStr = await _storage.read(key: key);
    if (existingStr == null || existingStr.isEmpty) {
      return [];
    }
    return List<Map<String, dynamic>>.from(jsonDecode(existingStr));
  }


}