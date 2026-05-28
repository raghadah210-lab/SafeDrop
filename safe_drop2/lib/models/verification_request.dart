class VerificationRequest {
  final String requestId;
  final String verifierDid;
  final String shippingName;
  final DateTime timestamp;

  VerificationRequest({
    required this.requestId,
    required this.verifierDid,
    required this.shippingName,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
    'request_id': requestId,
    'verifier_did': verifierDid,
    'shipping_name': shippingName,
    'timestamp': timestamp.toIso8601String(),
  };

  factory VerificationRequest.fromJson(Map<String, dynamic> json) => VerificationRequest(
    requestId: json['request_id'],
    verifierDid: json['verifier_did'],
    shippingName: json['shipping_name'],
    timestamp: DateTime.parse(json['timestamp']),
  );
}