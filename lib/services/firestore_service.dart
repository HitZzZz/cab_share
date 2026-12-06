import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/app_user.dart';
import '../models/ride.dart';
import '../models/ride_request.dart';

class FirestoreService {
  FirestoreService._();
  static final instance = FirestoreService._();

  final _db = FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');
  CollectionReference<Map<String, dynamic>> get _rides =>
      _db.collection('rides');
  CollectionReference<Map<String, dynamic>> get _requests =>
      _db.collection('requests');

  // ---------------------------------------------------------------- users

  Stream<AppUser?> userStream(String uid) => _users
      .doc(uid)
      .snapshots()
      .map((s) => s.exists ? AppUser.fromDoc(s) : null);

  Future<AppUser?> getUser(String uid) async {
    final s = await _users.doc(uid).get();
    return s.exists ? AppUser.fromDoc(s) : null;
  }

  Future<void> saveUser(AppUser user) =>
      _users.doc(user.uid).set(user.toMap(), SetOptions(merge: true));

  // ---------------------------------------------------------------- rides

  Future<void> createRide({
    required AppUser driver,
    required String origin,
    required String destination,
    required DateTime departureTime,
    required int seats,
    required int farePerSeat,
    String notes = '',
  }) {
    return _rides.add({
      'farePerSeat': farePerSeat,
      'driverId': driver.uid,
      'driverName': driver.name,
      'driverPhoto': driver.photoUrl,
      'carModel': driver.carModel ?? '',
      'from': origin,
      'to': destination,
      'departureTime': Timestamp.fromDate(departureTime),
      'totalSeats': seats,
      'availableSeats': seats,
      'status': RideStatus.open,
      'notes': notes,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Upcoming rides that still have seats, soonest first.
  Stream<List<Ride>> openRides() =>
      _rides.where('status', isEqualTo: RideStatus.open).snapshots().map((q) {
        final now = DateTime.now();
        final list = q.docs
            .map(Ride.fromDoc)
            .where((r) => r.departureTime.isAfter(now))
            .toList()
          ..sort((a, b) => a.departureTime.compareTo(b.departureTime));
        return list;
      });

  /// All rides of one driver, newest departure first.
  Stream<List<Ride>> driverRides(String driverId) => _rides
      .where('driverId', isEqualTo: driverId)
      .snapshots()
      .map((q) => q.docs.map(Ride.fromDoc).toList()
        ..sort((a, b) => b.departureTime.compareTo(a.departureTime)));

  Stream<Ride?> rideStream(String rideId) => _rides
      .doc(rideId)
      .snapshots()
      .map((s) => s.exists ? Ride.fromDoc(s) : null);

  /// Driver cancels a ride: every open request on it is cancelled too.
  Future<void> cancelRide(Ride ride) async {
    final reqs = await _requests
        .where('rideId', isEqualTo: ride.id)
        .where('driverId', isEqualTo: ride.driverId)
        .get();
    final batch = _db.batch();
    batch.update(_rides.doc(ride.id), {'status': RideStatus.cancelled});
    for (final doc in reqs.docs) {
      final status = doc.data()['status'];
      if (status == RequestStatus.pending || status == RequestStatus.accepted) {
        batch.update(doc.reference, {
          'status': RequestStatus.cancelled,
          'respondedAt': FieldValue.serverTimestamp(),
        });
      }
    }
    await batch.commit();
  }

  // ------------------------------------------------------------- requests

  /// Passenger asks for [seats] seats on [ride].
  Future<void> requestSeats(Ride ride, AppUser passenger, int seats) {
    return _requests.doc(RideRequest.docId(ride.id, passenger.uid)).set({
      'seats': seats,
      'farePerSeat': ride.farePerSeat,
      'rideId': ride.id,
      'driverId': ride.driverId,
      'passengerId': passenger.uid,
      'passengerName': passenger.name,
      'passengerPhone': passenger.phone,
      'passengerPhoto': passenger.photoUrl,
      'status': RequestStatus.pending,
      'from': ride.origin,
      'to': ride.destination,
      'departureTime': Timestamp.fromDate(ride.departureTime),
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Passenger withdraws a request that is still pending.
  Future<void> withdrawRequest(RideRequest req) =>
      _requests.doc(req.id).delete();

  /// Requests on one ride (driver view).
  Stream<List<RideRequest>> requestsForRide(String rideId, String driverId) =>
      _requests
          .where('rideId', isEqualTo: rideId)
          .where('driverId', isEqualTo: driverId)
          .snapshots()
          .map((q) => q.docs.map(RideRequest.fromDoc).toList());

  /// Every request on every trip this user drives, soonest trip first.
  Stream<List<RideRequest>> driverRequests(String driverId) => _requests
      .where('driverId', isEqualTo: driverId)
      .snapshots()
      .map((q) => q.docs.map(RideRequest.fromDoc).toList()
        ..sort((a, b) => a.departureTime.compareTo(b.departureTime)));

  /// All requests a passenger made, soonest trip first.
  Stream<List<RideRequest>> passengerRequests(String passengerId) => _requests
      .where('passengerId', isEqualTo: passengerId)
      .snapshots()
      .map((q) => q.docs.map(RideRequest.fromDoc).toList()
        ..sort((a, b) => a.departureTime.compareTo(b.departureTime)));

  /// The passenger's own request on one ride, or null if none yet.
  Stream<RideRequest?> passengerRequestForRide(
          String rideId, String passengerId) =>
      _requests
          .where('rideId', isEqualTo: rideId)
          .where('passengerId', isEqualTo: passengerId)
          .snapshots()
          .map(
              (q) => q.docs.isEmpty ? null : RideRequest.fromDoc(q.docs.first));

  /// Accepts a request and takes its seats, atomically. The driver's phone and
  /// number plate are copied onto the request so the passenger can see them.
  Future<void> acceptRequest(RideRequest req, AppUser driver) {
    return _db.runTransaction((tx) async {
      final rideRef = _rides.doc(req.rideId);
      final reqRef = _requests.doc(req.id);
      final rideSnap = await tx.get(rideRef);
      final reqSnap = await tx.get(reqRef);

      if (!rideSnap.exists || !reqSnap.exists) {
        throw Exception('This ride or request no longer exists.');
      }
      if (reqSnap.data()!['status'] != RequestStatus.pending) {
        throw Exception('This request was already handled.');
      }
      final ride = rideSnap.data()!;
      if (ride['status'] == RideStatus.cancelled) {
        throw Exception('This ride is cancelled.');
      }
      final seatsLeft = (ride['availableSeats'] as num).toInt();
      final wanted = ((reqSnap.data()!['seats'] ?? 1) as num).toInt();
      if (seatsLeft < wanted) {
        throw Exception(seatsLeft == 0
            ? 'No seats left on this ride.'
            : 'Only $seatsLeft seat${seatsLeft == 1 ? '' : 's'} left, '
                'but this request is for $wanted.');
      }

      final newSeats = seatsLeft - wanted;
      tx.update(rideRef, {
        'availableSeats': newSeats,
        'status': newSeats == 0 ? RideStatus.full : RideStatus.open,
      });
      tx.update(reqRef, {
        'status': RequestStatus.accepted,
        'driverName': driver.name,
        'driverPhone': driver.phone,
        'carModel': driver.carModel ?? '',
        'carNumber': driver.carNumber ?? '',
        'respondedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> rejectRequest(RideRequest req) => _requests.doc(req.id).update({
        'status': RequestStatus.rejected,
        'respondedAt': FieldValue.serverTimestamp(),
      });
}
