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
      did: "TrK8P4QuEn1j2eSR2dV8wt",
      role: "issuer",
      name: "شركة الشحن الرئيسية",
      address: "المقر الرئيسي",
      nationalId: "1234567890",
      identityHash: "default_issuer_hash",
      walletToken: "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJ3YWxsZXRfaWQiOiJhMDNlYzVkYy1jMjQ1LTQzMmQtOGM5OC1mZWUwODYyNmI5ZTkiLCJpYXQiOjE3NzkzMDM1NjJ9.5CKPvmIMenWiBRrek9ScO7liswrIpQZjdOAj0NnCXBU",
      walletId: "a03ec5dc-c245-432d-8c98-fee08626b9e9",
      walletKey: "final-issuer-key",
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