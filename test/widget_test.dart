import 'package:cab_share/models/ride.dart';
import 'package:cab_share/models/ride_request.dart';
import 'package:flutter_test/flutter_test.dart';

Ride _ride({String status = RideStatus.open, int seats = 2, Duration inFuture = const Duration(hours: 2)}) =>
    Ride(
      id: 'r1',
      driverId: 'd1',
      driverName: 'Driver',
      carModel: 'Swift',
      origin: 'A',
      destination: 'B',
      departureTime: DateTime.now().add(inFuture),
      totalSeats: 2,
      availableSeats: seats,
      status: status,
    );

void main() {
  test('request id is unique per ride and passenger', () {
    expect(RideRequest.docId('ride1', 'userA'), 'ride1_userA');
  });

  test('ride is bookable only when open, upcoming and has seats', () {
    expect(_ride().isBookable, isTrue);
    expect(_ride(seats: 0).isBookable, isFalse);
    expect(_ride(status: RideStatus.full).isBookable, isFalse);
    expect(_ride(status: RideStatus.cancelled).isBookable, isFalse);
    expect(_ride(inFuture: const Duration(hours: -1)).isBookable, isFalse);
  });
}
