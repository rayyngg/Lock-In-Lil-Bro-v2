class AppUserProfile {
  final String id;
  final String? email;
  final String username;
  final String? avatarUrl;
  final String? avatarPath;
  final int credits;
  final String? currentDeviceId;

  const AppUserProfile({
    required this.id,
    required this.email,
    required this.username,
    this.avatarUrl,
    this.avatarPath,
    required this.credits,
    this.currentDeviceId,
  });

  factory AppUserProfile.fromMap(Map<String, dynamic> map) {
    final email = map['email'] as String?;
    final username = (map['username'] as String?)?.trim();

    return AppUserProfile(
      id: map['id'] as String,
      email: email,
      username: username == null || username.isEmpty ? 'LilBro' : username,
      avatarUrl: map['avatar_url'] as String?,
      avatarPath: map['avatar_path'] as String?,
      credits: map['credits'] as int? ?? 0,
      currentDeviceId: map['current_device_id'] as String?,
    );
  }
}
