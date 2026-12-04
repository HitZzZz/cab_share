import 'package:cloud_firestore/cloud_firestore.dart';

/// Most seats a driver can offer on one trip.
const int kCarSeats = 5;

/// One account can do both: book seats on other people's trips, and — once
/// car details are added — post trips of their own.
class AppUser {
  final String uid;
  final String name;
  final String email;
  final String? photoUrl;
  final String phone;
  final String? carModel;
  final String? carNumber;

  const AppUser({
    required this.uid,
    required this.name,
    required this.email,
    required this.phone,
    this.photoUrl,
    this.carModel,
    this.carNumber,
  });

  /// Can post trips.
  bool get hasCar =>
      (carModel ?? '').trim().isNotEmpty && (carNumber ?? '').trim().isNotEmpty;

  String get firstName => name.trim().split(' ').first;

  factory AppUser.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data()!;
    return AppUser(
      uid: doc.id,
      name: d['name'] ?? '',
      email: d['email'] ?? '',
      photoUrl: d['photoUrl'],
      phone: d['phone'] ?? '',
      carModel: d['carModel'],
      carNumber: d['carNumber'],
    );
  }

  Map<String, dynamic> toMap() => {
        'name': name,
        'email': email,
        'photoUrl': photoUrl,
        'phone': phone,
        'carModel': carModel,
        'carNumber': carNumber,
        'updatedAt': FieldValue.serverTimestamp(),
      };
}
