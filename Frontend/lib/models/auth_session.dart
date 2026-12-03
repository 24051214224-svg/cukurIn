class AuthenticatedUser {
  const AuthenticatedUser({
    required this.id,
    required this.fullName,
    required this.email,
    required this.phoneNumber,
    required this.role,
  });

  factory AuthenticatedUser.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    if (id is! String && id is! num) {
      throw const FormatException('Respons pengguna tidak valid.');
    }

    return AuthenticatedUser(
      id: id.toString(),
      fullName: _requiredString(json, 'full_name'),
      email: _requiredString(json, 'email'),
      phoneNumber: _requiredString(json, 'phone_number'),
      role: _requiredString(json, 'role'),
    );
  }

  final String id;
  final String fullName;
  final String email;
  final String phoneNumber;
  final String role;

  static String _requiredString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is! String || value.isEmpty) {
      throw const FormatException('Respons pengguna tidak valid.');
    }
    return value;
  }
}

class AuthSession {
  const AuthSession({required this.accessToken, required this.user});

  final String accessToken;
  final AuthenticatedUser user;
}
