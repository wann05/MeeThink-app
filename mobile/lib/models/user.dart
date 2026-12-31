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
    final photo = json['profilePicture'] ?? json['photo_url'] ?? json['photoUrl'];
    final joined = json['joinedAt'] ?? json['created_at'] ?? json['createdAt'];
    return User(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Pengguna',
      email: json['email']?.toString() ?? '',
      phone: json['phone']?.toString() ?? '',
      profilePicture: photo?.toString(),
      joinedAt: joined?.toString(),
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

  User copyWith({
    String? id,
    String? name,
    String? email,
    String? phone,
    String? profilePicture,
    bool clearProfilePicture = false,
    String? joinedAt,
    String? role,
  }) {
    return User(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      profilePicture:
          clearProfilePicture ? null : (profilePicture ?? this.profilePicture),
      joinedAt: joinedAt ?? this.joinedAt,
      role: role ?? this.role,
    );
  }

  bool get isAdmin => role == 'admin';
}
