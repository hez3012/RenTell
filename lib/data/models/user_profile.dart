enum AppRole { owner, tenant }

extension AppRoleLabel on AppRole {
  String get label => switch (this) {
    AppRole.owner => 'Owner',
    AppRole.tenant => 'Tenant',
  };
}

class UserProfile {
  const UserProfile({
    required this.id,
    required this.role,
    required this.displayName,
    required this.email,
    required this.contactNumber,
    this.photoPath,
    this.onboardingStep,
    this.onboardingCompletedAt,
  });

  final String id;
  final AppRole role;
  final String displayName;
  final String email;
  final String contactNumber;
  final String? photoPath;
  final String? onboardingStep;
  final DateTime? onboardingCompletedAt;

  bool get isOwner => role == AppRole.owner;
  bool get isTenant => role == AppRole.tenant;
  bool get onboardingCompleted => onboardingCompletedAt != null;

  String get initials {
    final List<String> parts = displayName
        .trim()
        .split(RegExp(r'\s+'))
        .where((String p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  UserProfile copyWith({
    String? displayName,
    String? contactNumber,
    String? photoPath,
    String? onboardingStep,
    DateTime? onboardingCompletedAt,
  }) {
    return UserProfile(
      id: id,
      role: role,
      displayName: displayName ?? this.displayName,
      email: email,
      contactNumber: contactNumber ?? this.contactNumber,
      photoPath: photoPath ?? this.photoPath,
      onboardingStep: onboardingStep ?? this.onboardingStep,
      onboardingCompletedAt:
          onboardingCompletedAt ?? this.onboardingCompletedAt,
    );
  }
}
