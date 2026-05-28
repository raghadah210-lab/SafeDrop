class Credential {
  final String referent;
  final String schemaId;
  final String credDefId;
  final Map<String, String> attrs;
  final DateTime issuedAt;

  Credential({
    required this.referent,
    required this.schemaId,
    required this.credDefId,
    required this.attrs,
    required this.issuedAt,
  });

  Map<String, dynamic> toJson() => {
    'referent': referent,
    'schema_id': schemaId,
    'cred_def_id': credDefId,
    'attrs': attrs,
    'issued_at': issuedAt.toIso8601String(),
  };

  factory Credential.fromJson(Map<String, dynamic> json) => Credential(
    referent: json['referent'],
    schemaId: json['schema_id'],
    credDefId: json['cred_def_id'],
    attrs: Map<String, String>.from(json['attrs']),
    issuedAt: DateTime.parse(json['issued_at']),
  );
}