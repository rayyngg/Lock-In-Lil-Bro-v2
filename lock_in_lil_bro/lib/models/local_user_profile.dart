class LocalUserProfile {
  final String username;
  final String? profileImagePath;

  const LocalUserProfile({
    required this.username,
    this.profileImagePath,
  });

  LocalUserProfile copyWith({
    String? username,
    String? profileImagePath,
    bool clearProfileImage = false,
  }) {
    return LocalUserProfile(
      username: username ?? this.username,
      profileImagePath: clearProfileImage
          ? null
          : profileImagePath ?? this.profileImagePath,
    );
  }
}