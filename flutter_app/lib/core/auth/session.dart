class Session {
  final String token;
  final String role; // 'admin' | 'vendor'
  final String adminId;
  final String? vendorId;

  const Session({
    required this.token,
    required this.role,
    required this.adminId,
    this.vendorId,
  });

  Map<String, dynamic> toJson() => {
        'token': token,
        'role': role,
        'adminId': adminId,
        'vendorId': vendorId,
      };

  factory Session.fromJson(Map<String, dynamic> json) {
    return Session(
      token: (json['token'] ?? '').toString(),
      role: (json['role'] ?? '').toString(),
      adminId: (json['adminId'] ?? '').toString(),
      vendorId: json['vendorId']?.toString(),
    );
  }
}
