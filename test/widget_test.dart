import 'package:cab_share/models/ride.dart';
import 'package:cab_share/models/ride_request.dart';
import 'package:cab_share/widgets/common.dart';
import 'package:flutter_test/flutter_test.dart';

Ride _ride(
        {String status = RideStatus.open,
        int seats = 2,
        Duration inFuture = const Duration(hours: 2)}) =>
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

  test('request total fare is seats × fare per seat', () {
    RideRequest req({int seats = 1, int fare = 0}) => RideRequest(
          id: 'r1_p1',
          rideId: 'r1',
          driverId: 'd1',
          passengerId: 'p1',
          passengerName: 'P',
          passengerPhone: '9999999999',
          status: RequestStatus.pending,
          origin: 'A',
          destination: 'B',
          departureTime: DateTime.now(),
          seats: seats,
          farePerSeat: fare,
        );
    expect(req(seats: 3, fare: 250).totalFare, 750);
    expect(req(seats: 2).totalFare, 0);
  });

  test('fare and seat labels', () {
    expect(formatFare(0), 'Free');
    expect(formatFare(1250), '₹1,250');
    expect(formatFare(150000), '₹1,50,000');
    expect(seatsLabel(1), '1 seat');
    expect(seatsLabel(4), '4 seats');
  });

  test('ride is bookable only when open, upcoming and has seats', () {
    expect(_ride().isBookable, isTrue);
    expect(_ride(seats: 0).isBookable, isFalse);
    expect(_ride(status: RideStatus.full).isBookable, isFalse);
    expect(_ride(status: RideStatus.cancelled).isBookable, isFalse);
    expect(_ride(inFuture: const Duration(hours: -1)).isBookable, isFalse);
  });
}
