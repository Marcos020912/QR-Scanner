class AuthUser {
  const AuthUser({
    required this.userId,
    required this.username,
    required this.displayName,
    required this.isAdmin,
    required this.permissions,
  });

  final String userId;
  final String username;
  final String displayName;
  final bool isAdmin;
  final List<String> permissions;

  String get role => isAdmin ? 'admin' : 'trabajador';

  bool hasPermission(String permissionKey) {
    return isAdmin || permissions.contains(permissionKey);
  }
}
