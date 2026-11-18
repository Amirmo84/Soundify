/// The signed-in user (`GET /users/me/`).
class User {
  const User({
    required this.id,
    required this.email,
    required this.username,
    this.displayName,
  });

  final String id;
  final String email;
  final String username;
  final String? displayName;

  /// Name to show in the UI.
  String get name =>
      (displayName != null && displayName!.isNotEmpty) ? displayName! : username;

  /// Accepts the user object directly or wrapped as `{"user": {...}}`.
  factory User.fromJson(Map<String, dynamic> json) {
    final j = json['user'] is Map
        ? Map<String, dynamic>.from(json['user'] as Map)
        : json;
    return User(
      id: j['id']?.toString() ?? '',
      email: j['email']?.toString() ?? '',
      username: j['username']?.toString() ?? '',
      displayName: (j['display_name'] ?? j['displayName'])?.toString(),
    );
  }
}
