import 'package:cloud_firestore/cloud_firestore.dart';

/// A TJ Connect user profile backed by `users/{uid}`.
class AppUser {
  final String uid;
  final String username;
  final String usernameLower;
  final String email;
  final String? photoUrl;
  final bool online;
  final DateTime lastSeen;

  const AppUser({
    required this.uid,
    required this.username,
    required this.usernameLower,
    required this.email,
    this.photoUrl,
    required this.online,
    required this.lastSeen,
  });

  static DateTime _toDateTime(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  factory AppUser.fromMap(String uid, Map<String, dynamic> m) {
    final username = (m['username'] as String?) ?? '';
    return AppUser(
      uid: uid,
      username: username,
      usernameLower:
          (m['usernameLower'] as String?) ?? username.toLowerCase(),
      email: (m['email'] as String?) ?? '',
      photoUrl: _nonEmpty(m['photoUrl'] as String?),
      online: (m['online'] as bool?) ?? false,
      lastSeen: _toDateTime(m['lastSeen']),
    );
  }

  static String? _nonEmpty(String? s) =>
      (s == null || s.isEmpty) ? null : s;

  Map<String, dynamic> toMap() => {
        'username': username,
        'usernameLower': usernameLower,
        'email': email,
        'photoUrl': photoUrl ?? '',
        'online': online,
        'lastSeen': Timestamp.fromDate(lastSeen),
      };
}
