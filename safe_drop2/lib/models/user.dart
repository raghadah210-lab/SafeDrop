class User {
  final String did;
  final String role;
  final String name;
  final String? address;
  final String? nationalId;
  final String? identityHash;
  final String? walletToken;
  final String? walletId;
  final String? walletKey;
  final DateTime createdAt;

  User({
    required this.did,
    required this.role,
    required this.name,
    this.address,
    this.nationalId,
    this.identityHash,
    this.walletToken,
    this.walletId,
    this.walletKey,
    required this.createdAt,
  });

  // إنشاء حساب Issuer افتراضي
  static User createDefaultIssuer() {
    return User(
      did: "3Ee4zUBmdh2NPz8iv8MtmV",
      role: "issuer",
      name: "شركة الشحن الرئيسية",
      address: "المقر الرئيسي",
      nationalId: "1234567890",
      identityHash: "default_issuer_hash",
      walletToken: "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJ3YWxsZXRfaWQiOiJlOWQzMzMwYi1kNzY1LTQzOTctODI4Mi1iODgzZGI4MWEwZjAiLCJpYXQiOjE3Nzg3MDQwNTB9.jiao8RDrtgVfbEhKtW8EwJM_-VUEwpp5aoPW8LIEeuw",
      walletId: "e9d3330b-d765-4397-8282-b883db81a0f0",
      walletKey: "new-issuer-key",
      createdAt: DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
    'did': did,
    'role': role,
    'name': name,
    'address': address,
    'national_id': nationalId,
    'identity_hash': identityHash,
    'wallet_token': walletToken,
    'wallet_id': walletId,
    'wallet_key': walletKey,
    'created_at': createdAt.toIso8601String(),
  };

  factory User.fromJson(Map<String, dynamic> json) => User(
    did: json['did'],
    role: json['role'],
    name: json['name'],
    address: json['address'],
    nationalId: json['national_id'],
    identityHash: json['identity_hash'],
    walletToken: json['wallet_token'],
    walletId: json['wallet_id'],
    walletKey: json['wallet_key'],
    createdAt: DateTime.parse(json['created_at']),
  );
}