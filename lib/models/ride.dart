import 'package:cloud_firestore/cloud_firestore.dart';

class RideStatus {
  static const open = 'open';
  static const full = 'full';
  static const cancelled = 'cancelled';
}

/// A trip a driver posts: from A to B at a given time, with free seats.
///
/// Holds only public info. The driver's phone and number plate are given to a
/// passenger only once the driver accepts their request (see [RideRequest]).
class Ride {
  final String id;
  final String driverId;
  final String driverName;
  final String? driverPhoto;
  final String carModel;
  final String origin;
  final String destination;
  final DateTime departureTime;
  final int totalSeats;
  final int availableSeats;
  final String status;
  final String notes;

  /// Price of one seat in rupees; 0 = free.
  final int farePerSeat;

  const Ride({
    required this.id,
    required this.driverId,
    required this.driverName,
    required this.carModel,
    required this.origin,
    required this.destination,
    required this.departureTime,
    required this.totalSeats,
    required this.availableSeats,
    required this.status,
    this.driverPhoto,
    this.notes = '',
    this.farePerSeat = 0,
  });

  bool get isBookable =>
      status == RideStatus.open &&
      availableSeats > 0 &&
      departureTime.isAfter(DateTime.now());

  factory Ride.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data()!;
    return Ride(
      id: doc.id,
      driverId: d['driverId'],
      driverName: d['driverName'] ?? '',
      driverPhoto: d['driverPhoto'],
      carModel: d['carModel'] ?? '',
      origin: d['from'] ?? '',
      destination: d['to'] ?? '',
      departureTime: (d['departureTime'] as Timestamp).toDate(),
      totalSeats: d['totalSeats'] ?? 0,
      availableSeats: d['availableSeats'] ?? 0,
      status: d['status'] ?? RideStatus.open,
      notes: d['notes'] ?? '',
      farePerSeat: ((d['farePerSeat'] ?? 0) as num).toInt(),
    );
  }
}
