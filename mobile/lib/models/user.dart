class User {
  final String id;
  final String name;
  final String email;
  final String phone;
  final String? profilePicture;
  final String? joinedAt;
  final String role;

  const User({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    this.profilePicture,
    this.joinedAt,
    required this.role,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Pengguna',
      email: json['email']?.toString() ?? '',
      phone: json['phone']?.toString() ?? '',
      profilePicture: json['profilePicture']?.toString(),
      joinedAt: json['joinedAt']?.toString(),
      role: json['role']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'phone': phone,
        'profilePicture': profilePicture,
        'joinedAt': joinedAt,
        'role': role,
      };

  bool get isAdmin => role == 'admin';
}
