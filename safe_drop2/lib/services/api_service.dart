import 'dart:convert';
import 'package:http/http.dart' as http;
import '../services/secure_storage_service.dart';

class ApiService {
  static const String baseUrl = 'http://192.168.8.192:8000';

  // ============================================================
  // Helper: الحصول على التوكن من DID
  // ============================================================

  static Future<String?> _getTokenForDid(String did) async {
    print("🔍 _getTokenForDid called for DID: $did");

    final user = await SecureStorageService.getAccount(did);

    if (user == null) {
      print("❌ User not found for DID: $did");
      return null;
    }

    print("✅ User found: ${user.name}");
    print("✅ Token exists: ${user.walletToken != null}");
    if (user.walletToken != null) {
      print("✅ Token: ${user.walletToken!.substring(0, 50)}...");
    }

    return user.walletToken;
  }

  // ============================================================
  // Auth APIs
  // ============================================================

  static Future<Map<String, dynamic>> registerHolder({
    required String name,
    required String address,
    required String nationalId,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/auth/register/holder'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'name': name,
        'address': address,
        'national_id': nationalId,
      }),
    );
    return jsonDecode(response.body);
  }

  static Future<Map<String, dynamic>> registerVerifier({
    required String name,
    required String address,
    required String nationalId,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/auth/register/verifier'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'name': name,
        'address': address,
        'national_id': nationalId,
      }),
    );
    return jsonDecode(response.body);
  }

  static Future<Map<String, dynamic>> login({
    required String did,
    required String role,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/auth/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'did': did,
        'role': role,
      }),
    );
    return jsonDecode(response.body);
  }

  // ============================================================
  // Holder APIs
  // ============================================================

  static Future<Map<String, dynamic>> acceptInvitation({
    required String holderDid,
  }) async {
    final token = await _getTokenForDid(holderDid);
    if (token == null) {
      return {'status': 'error', 'message': 'لم يتم العثور على توكن للمستخدم'};
    }

    final response = await http.post(
      Uri.parse('$baseUrl/api/holder/accept-invitation'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'holder_token': token,
        'holder_did': holderDid,
      }),
    );
    return jsonDecode(response.body);
  }

  static Future<Map<String, dynamic>> getCredentials({
    required String holderDid,
  }) async {
    final token = await _getTokenForDid(holderDid);
    if (token == null) {
      return {'status': 'error', 'message': 'لم يتم العثور على توكن للمستخدم'};
    }

    final response = await http.post(
      Uri.parse('$baseUrl/api/holder/credentials'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'holder_token': token,
      }),
    );
    return jsonDecode(response.body);
  }


  static Future<Map<String, dynamic>> respondVerification({
    required String requestId,
    required String response,
    required String holderDid,
    required String shippingName,
    required String identityHash,
  }) async {
    final token = await _getTokenForDid(holderDid);
    if (token == null) {
      return {'status': 'error', 'message': 'لم يتم العثور على توكن للمستخدم'};
    }

    final responseHttp = await http.post(
      Uri.parse('$baseUrl/api/holder/respond-verification'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'request_id': requestId,
        'response': response,
        'holder_token': token,
        'holder_did': holderDid,
        'shipping_name': shippingName,
        'identity_hash': identityHash,
      }),
    );

    final result = jsonDecode(responseHttp.body);

    // ✅ تأكد من أن النتيجة تحتوي على pres_ex_id
    print("📱 respondVerification result: $result");

    return result;
  }


  // ============================================================
  // Verifier APIs - لامركزية حقيقية
  // ============================================================

  static Future<Map<String, dynamic>> getVerifierConnections({
    required String verifierDid,
  }) async {
    final token = await _getTokenForDid(verifierDid);
    if (token == null) {
      return {'status': 'error', 'message': 'لم يتم العثور على توكن للمستخدم'};
    }

    final response = await http.post(
      Uri.parse('$baseUrl/api/verifier/credentials'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'verifier_token': token,
        'verifier_did': verifierDid,
      }),
    );
    return jsonDecode(response.body);
  }



  static Future<Map<String, dynamic>> requestVerification({
    required String verifierDid,
    required String shippingName,
    required String holderDid,
    required String holderToken,  // ✅ إضافة holder_token
  }) async {
    final token = await _getTokenForDid(verifierDid);
    if (token == null) {
      return {'status': 'error', 'message': 'لم يتم العثور على توكن للمستخدم'};
    }

    final response = await http.post(
      Uri.parse('$baseUrl/api/verifier/request-verification'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'verifier_token': token,
        'verifier_did': verifierDid,
        'shipping_name': shippingName,
        'holder_did': holderDid,
        'holder_token': holderToken,  // ✅ إضافة holder_token
      }),
    );

    return jsonDecode(response.body);
  }



  static Future<Map<String, dynamic>> verifyProof({
    required String proof,
    required String verifierDid,
    required String presExId,
    String? realHolderHash,  // ✅ أضف هذا
  }) async {
    final token = await _getTokenForDid(verifierDid);
    if (token == null) {
      return {'verified': false, 'message': 'لم يتم العثور على توكن للمستخدم'};
    }

    final response = await http.post(
      Uri.parse('$baseUrl/api/verifier/verify-proof'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'proof': proof,
        'verifier_did': verifierDid,
        'verifier_token': token,
        'pres_ex_id': presExId,
        'real_holder_hash': realHolderHash,  // ✅ أضف هذا
      }),
    );

    return jsonDecode(response.body);
  }

  static Future<Map<String, dynamic>> getVerificationLogsLocal({
    required String verifierDid,
  }) async {
    final logsStr = await SecureStorageService.getVerificationLogs(verifierDid);
    if (logsStr == null) {
      return {'status': 'success', 'logs': []};
    }
    return {
      'status': 'success',
      'logs': jsonDecode(logsStr),
    };
  }

  static Future<Map<String, dynamic>> getPendingRequests({
    required String verifierDid,
  }) async {
    final requestsStr = await SecureStorageService.getVerificationRequests(verifierDid);
    if (requestsStr == null) {
      return {'status': 'success', 'requests': []};
    }
    return {
      'status': 'success',
      'requests': jsonDecode(requestsStr),
    };
  }

  // ============================================================
  // Issuer APIs
  // ============================================================

  static Future<Map<String, dynamic>> getIssuerData() async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/issuer/credentials'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({}),
    );
    return jsonDecode(response.body);
  }

  static Future<Map<String, dynamic>> issueCredential({
    required String holderDid,
    required String holderIdentityHash,
    required String verifierDid,
    required String shippingName,
    required String shippingType,
    String? issuerIdentityHash,
  }) async {
    final holderToken = await _getTokenForDid(holderDid);
    if (holderToken == null) {
      return {'status': 'error', 'message': 'لم يتم العثور على توكن للمستخدم Holder'};
    }

    final response = await http.post(
      Uri.parse('$baseUrl/api/issuer/issue'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'holder_token': holderToken,
        'holder_did': holderDid,
        'holder_identity_hash': holderIdentityHash,
        'verifier_did': verifierDid,
        'shipping_name': shippingName,
        'shipping_type': shippingType,
        'issuer_identity_hash': issuerIdentityHash,  // ✅ أضف هذا
      }),
    );
    return jsonDecode(response.body);
  }



  // إضافة شحنة إلى Verifier
// إضافة شحنة إلى Verifier
  static Future<Map<String, dynamic>> addShipmentToVerifier({
    required String verifierDid,
    required String holderDid,
    required String shippingName,
    required String shippingType,
    required String holderIdentityHash,
  }) async {
    print("📤 addShipmentToVerifier called");
    print("  verifierDid: $verifierDid");
    print("  holderDid: $holderDid");
    print("  shippingName: $shippingName");

    final response = await http.post(
      Uri.parse('$baseUrl/api/verifier/add-shipment'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'verifier_did': verifierDid,
        'holder_did': holderDid,
        'shipping_name': shippingName,
        'shipping_type': shippingType,
        'holder_identity_hash': holderIdentityHash,
      }),
    );

    final result = jsonDecode(response.body);
    print("📤 addShipmentToVerifier response: ${result['status']}");

    if (result['status'] == 'success' && result['shipment'] != null) {
      // ✅ تخزين الشحنة محلياً على جهاز Verifier
      // الحصول على طلبات التحقق الحالية
      final existingRequests = await SecureStorageService.getVerificationRequests(verifierDid);
      List<dynamic> requestsList = [];
      if (existingRequests != null && existingRequests.isNotEmpty) {
        requestsList = jsonDecode(existingRequests);
      }

      // إضافة الشحنة الجديدة
      requestsList.add(result['shipment']);

      // حفظ القائمة المحدثة
      await SecureStorageService.saveVerificationRequests(verifierDid, jsonEncode(requestsList));
      print("✅ Shipment stored locally for verifier: $verifierDid");
      print("📦 Total shipments: ${requestsList.length}");
    }

    return result;
  }

// الحصول على طلبات الإثبات (presentation records) لـ Holder
  static Future<Map<String, dynamic>> getPresentationRecords({
    required String holderDid,
  }) async {
    final token = await _getTokenForDid(holderDid);
    if (token == null) {
      return {'status': 'error', 'message': 'لم يتم العثور على توكن للمستخدم'};
    }

    final response = await http.post(
      Uri.parse('$baseUrl/api/holder/presentation-records'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'holder_token': token,
      }),
    );

    return jsonDecode(response.body);
  }


  static Future<Map<String, dynamic>> respondVerificationWithPresExId({
    required String requestId,
    required String response,
    required String holderDid,
    required String shippingName,
    required String identityHash,
    required String presExId,
    required String threadId,  // ✅ أضف هذا
  }) async {
    final token = await _getTokenForDid(holderDid);
    if (token == null) {
      return {'status': 'error', 'message': 'لم يتم العثور على توكن للمستخدم'};
    }

    final responseHttp = await http.post(
      Uri.parse('$baseUrl/api/holder/respond-verification-with-pres-ex-id'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'request_id': requestId,
        'response': response,
        'holder_token': token,
        'holder_did': holderDid,
        'shipping_name': shippingName,
        'identity_hash': identityHash,
        'pres_ex_id': presExId,
        'thread_id': threadId,  // ✅ أضف هذا
      }),
    );

    return jsonDecode(responseHttp.body);
  }


}