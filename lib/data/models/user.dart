/// A user, as returned in the login response (`user`) and by `/users/me/`:
/// `{id, username, email, display_name, avatar_url}`.
class User {
  const User({
    required this.id,
    required this.email,
    required this.username,
    this.displayName,
    this.avatarUrl,
  });

  final String id;
  final String email;
  final String username;
  final String? displayName;
  final String? avatarUrl;

  /// Name to show in the UI.
  String get name =>
      (displayName != null && displayName!.isNotEmpty) ? displayName! : username;

  factory User.fromJson(Map<String, dynamic> json) => User(
        id: json['id'].toString(),
        email: json['email']?.toString() ?? '',
        username: json['username']?.toString() ?? '',
        displayName: json['display_name'] as String?,
        avatarUrl: json['avatar_url'] as String?,
      );
}
