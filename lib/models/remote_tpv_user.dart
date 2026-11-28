class RemoteTpvUser {
  final int userId;
  final String username;
  final String displayName;
  final bool isActive;
  final int failedLoginCount;
  final DateTime? createdAt;
  final DateTime? lastLoginAt;
  final DateTime? lockedUntil;
  final List<String> storeIds;
  final List<String> permissions;

  const RemoteTpvUser({
    required this.userId,
    required this.username,
    required this.displayName,
    required this.isActive,
    required this.failedLoginCount,
    required this.createdAt,
    required this.lastLoginAt,
    required this.lockedUntil,
    required this.storeIds,
    required this.permissions,
  });
}
