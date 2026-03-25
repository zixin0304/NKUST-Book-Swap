class User {
  final int id;
  final String name;
  final String email;
  final String avatarUrl;
  final String createdTime;

  User({
    required this.id,
    required this.name,
    required this.email,
    required this.avatarUrl,
    required this.createdTime,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['UsersID'] ?? 0,
      // 如果後端給 null，這裡會變成 "使用者"
      name: json['Name'] ?? '使用者', 
      email: json['Email'] ?? '',
      avatarUrl: json['AvatarURL'] ?? '', 
      createdTime: json['CreatedTime'] ?? '',
    );
  }
}