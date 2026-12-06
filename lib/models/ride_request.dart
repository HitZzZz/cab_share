import 'package:cloud_firestore/cloud_firestore.dart';

class RequestStatus {
  static const pending = 'pending';
  static const accepted = 'accepted';
  static const rejected = 'rejected';
  static const cancelled = 'cancelled';
}

/// A passenger asking for a seat on a ride.
///
/// Document id is `<rideId>_<passengerId>`, so one passenger can request a
/// ride only once. The driver contact fields are filled in when the driver
/// accepts.
class RideRequest {
  final String id;
  final String rideId;
  final String driverId;
  final String passengerId;
  final String passengerName;
  final String passengerPhone;
  final String? passengerPhoto;
  final String status;

  /// How many seats the passenger asked for, and the fare per seat when
  /// they asked.
  final int seats;
  final int farePerSeat;
  int get totalFare => seats * farePerSeat;

  // Copy of the trip, so the passenger's list needs no extra reads.
  final String origin;
  final String destination;
  final DateTime departureTime;

  // Shared with the passenger after acceptance.
  final String? driverName;
  final String? driverPhone;
  final String? carModel;
  final String? carNumber;

  const RideRequest({
    required this.id,
    required this.rideId,
    required this.driverId,
    required this.passengerId,
    required this.passengerName,
    required this.passengerPhone,
    required this.status,
    required this.origin,
    required this.destination,
    required this.departureTime,
    this.seats = 1,
    this.farePerSeat = 0,
    this.passengerPhoto,
    this.driverName,
    this.driverPhone,
    this.carModel,
    this.carNumber,
  });

  static String docId(String rideId, String passengerId) =>
      '${rideId}_$passengerId';

  factory RideRequest.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data()!;
    return RideRequest(
      id: doc.id,
      rideId: d['rideId'],
      driverId: d['driverId'],
      passengerId: d['passengerId'],
      passengerName: d['passengerName'] ?? '',
      passengerPhone: d['passengerPhone'] ?? '',
      passengerPhoto: d['passengerPhoto'],
      status: d['status'] ?? RequestStatus.pending,
      seats: ((d['seats'] ?? 1) as num).toInt(),
      farePerSeat: ((d['farePerSeat'] ?? 0) as num).toInt(),
      origin: d['from'] ?? '',
      destination: d['to'] ?? '',
      departureTime: (d['departureTime'] as Timestamp).toDate(),
      driverName: d['driverName'],
      driverPhone: d['driverPhone'],
      carModel: d['carModel'],
      carNumber: d['carNumber'],
    );
  }
}
