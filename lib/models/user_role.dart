/// Enum representing user roles in the ride-sharing app
enum UserRole {
  rider('rider'),
  driver('driver');

  final String value;

  const UserRole(this.value);

  /// Convert string to UserRole enum
  factory UserRole.fromString(String value) {
    return UserRole.values.firstWhere(
      (role) => role.value == value.toLowerCase(),
      orElse: () => UserRole.rider,
    );
  }

  /// Convert UserRole enum to string
  String toJson() => value;
}
