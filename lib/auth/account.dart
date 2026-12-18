// The account's profile. Lives in Firestore at users/{uid}, with a copy on
// the phone so the app opens instantly, even offline.
// The password is handled by Firebase Auth and never touches our data.
class Account {
  final String id; // Firebase uid
  final String email; // lower case
  String username; // lower case, unique (see usernames/{name})
  final String role; // 'driver' | 'customer'
  String first;
  String last;
  String phone;
  final int createdAt;

  Account({
    required this.id,
    required this.email,
    required this.username,
    required this.role,
    required this.first,
    required this.last,
    required this.phone,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'email': email,
        'username': username,
        'role': role,
        'first': first,
        'last': last,
        'phone': phone,
        'createdAt': createdAt,
      };

  factory Account.fromJson(String id, Map<String, dynamic> j) => Account(
        id: id,
        email: (j['email'] as String?) ?? '',
        username: (j['username'] as String?) ?? '',
        role: (j['role'] as String?) ?? 'driver',
        first: (j['first'] as String?) ?? '',
        last: (j['last'] as String?) ?? '',
        phone: (j['phone'] as String?) ?? '',
        createdAt: (j['createdAt'] as num?)?.toInt() ?? 0,
      );
}
