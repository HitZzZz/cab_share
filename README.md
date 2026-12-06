# Cab Share

A Flutter ride-sharing app. Anyone driving from point A to point B posts a trip with a date, departure time and up to 5 free seats. Others request a seat. When the driver accepts, a seat is taken and the passenger sees the driver's mobile number, car and number plate.

Sign-in is with Google (Firebase Auth), and data lives in Cloud Firestore (project `cab-share-b91c`). The app has light and dark themes: it follows the phone's setting, or you choose one in the account menu.

## Download the APK

[`apk/cab_share.apk`](apk/cab_share.apk) is a ready-to-install Android build (release, version 1.0.0, about 21 MB). It's for 64-bit ARM phones (`arm64-v8a`), which covers nearly every Android phone from the last several years. To install it, open the file on the phone and allow **Install unknown apps** when Android asks.

It's signed with the debug key, so Google sign-in works with the SHA-1 already registered in Firebase. Before publishing on Google Play, create your own release signing key (and add its SHA-1 to Firebase).

To update the APK after changing the app:

```powershell
flutter build apk --release --split-per-abi
Copy-Item build\app\outputs\flutter-apk\app-arm64-v8a-release.apk apk\cab_share.apk -Force
```

## How it works

There are no fixed roles: one account can book seats one day and drive the next.

| Tab | What you can do |
| --- | --- |
| **Find rides** | Search by place, filter by date (Today, Tomorrow, the next few days, or pick a date), see the fare per seat, open a trip, pick how many seats you want (up to the seats left) and request them, and withdraw a pending request |
| **Bookings** | See your requests, upcoming and past, with seats and total fare. Once a request is confirmed, you see the driver's name, mobile number, car and number plate, with a **Call** button |
| **Requests** | For drivers: every request on your upcoming trips in one place, with a badge for the ones waiting. Shows seats wanted and fare, with **Accept** / **Decline**, plus your confirmed passengers and expected earnings |
| **My trips** | Post a trip (from, to, date, departure time, 1–5 seats, fare per seat in ₹ (0 = free), notes), manage requests per trip, call confirmed passengers, and cancel a trip. Accepting takes all the requested seats at once, and the trip shows **Full** at 0 |

To post trips, add your car once. Either turn on **I also drive** in your profile, or add it when you're asked the first time you tap **Post a trip**.

### Data (Firestore)

- `users/{uid}`: name, email, photo, phone, plus carModel and carNumber if you drive
- `rides/{rideId}`: driver id, name, car model, from, to, departureTime, totalSeats, availableSeats, farePerSeat, status (`open` / `full` / `cancelled`)
- `requests/{rideId}_{passengerId}`: passenger info, seats, farePerSeat and status (`pending` / `accepted` / `rejected` / `cancelled`). When the driver accepts, their phone, car and number plate are copied here

Accepting is a Firestore **transaction**: it re-checks the free seats, so two passengers can't get the last seat. `firestore.rules` does these things:

- keeps phone numbers private until a request is accepted
- limits a request to the seats still free, at the trip's own fare, and makes accepting take exactly the requested seats
- locks the fare once a trip is posted
- lets only people with car details post trips
- stops you from booking your own trip

## Setup (one time)

You need a Firebase project; the app won't start without one. (These steps are already done for `cab-share-b91c`.)

1. **Create the Firebase project** at <https://console.firebase.google.com>.
   - *Authentication → Sign-in method →* enable **Google**.
   - *Firestore Database →* create a database.
2. **Connect the app**. This replaces `lib/firebase_options.dart` and adds `google-services.json`:
   ```powershell
   npm install -g firebase-tools
   firebase login
   dart pub global activate flutterfire_cli
   flutterfire configure --platforms=android,ios
   ```
3. **Android: add your SHA-1.** Without it, Google sign-in fails with `ApiException: 10`:
   ```powershell
   cd android; .\gradlew signingReport
   ```
   In the Firebase console, go to *Project settings → your Android app → Add fingerprint* and paste the `SHA1` of the `debug` variant. Then run `flutterfire configure` again.
4. **iOS only**: open `ios/Runner/GoogleService-Info.plist`, copy `REVERSED_CLIENT_ID`, and add it as a URL scheme in `ios/Runner/Info.plist`:
   ```xml
   <key>CFBundleURLTypes</key>
   <array>
     <dict>
       <key>CFBundleURLSchemes</key>
       <array><string>com.googleusercontent.apps.XXXX</string></array>
     </dict>
   </array>
   ```
5. **Security rules**:
   ```powershell
   firebase deploy --only firestore:rules
   ```
6. Run it:
   ```powershell
   flutter run
   ```

To test both sides, use two Google accounts: post a trip with one, then request a seat with the other.

## Ads (Google AdMob)

The home screen shows an adaptive banner above the bottom tabs. Before ads load, the Google consent form appears for users where the law requires it (EEA, UK, Switzerland). Those users can change their choice later under **Ad privacy settings** in the account menu.

**Android uses the real AdMob IDs** (app `ca-app-pub-3577606735220194~1246249897`, banner `ca-app-pub-3577606735220194/5833408344`). iOS still uses Google's test IDs. The developer phone is registered as a test device in `lib/services/ads_service.dart` (`_testDeviceIds`), so it always gets test ads. Add the ID of any other phone you test on there too.

To set up IDs for a new platform or app:

1. Create an app at <https://admob.google.com> (Apps → Add app), then create a **Banner** ad unit.
2. Replace the test IDs with yours:
   - App ID (`ca-app-pub-XXXX~YYYY`): `android/app/src/main/AndroidManifest.xml` (`com.google.android.gms.ads.APPLICATION_ID`) and `ios/Runner/Info.plist` (`GADApplicationIdentifier`)
   - Banner unit ID (`ca-app-pub-XXXX/ZZZZ`): `AdIds.banner` in `lib/services/ads_service.dart`
3. In AdMob, under *Privacy & messaging*, create a **GDPR** message. Without it, the consent form won't appear.
4. Publish an `app-ads.txt` file on your developer website.

Never tap real ads in your own app, because AdMob can suspend your account for it. Keep the test IDs while developing, or add your phone as a test device in AdMob.

## Project layout

```
lib/
  main.dart                    Firebase init, theme, AuthGate (login → profile → home)
  firebase_options.dart        generated by `flutterfire configure`
  theme/                       light and dark themes, saved theme choice
  models/                      AppUser, Ride, RideRequest
  services/
    auth_service.dart          Google sign-in / sign-out
    firestore_service.dart     rides, requests, accept transaction
  screens/
    login_screen.dart
    profile_setup_screen.dart  name, phone, optional car
    home_screen.dart           3 tabs and "Post a trip"
    tabs/                      find rides, my bookings, my trips
    trips/                     post trip, trip requests (driver), ride detail (passenger)
  widgets/                     ride card, date badge, route, contact card, account menu
firestore.rules
```

## Ideas for next steps

- Let a passenger cancel an accepted seat and give the seat back (needs a Cloud Function or a rule change)
- Push notifications for new requests and acceptances (Firebase Cloud Messaging)
- Map-based pickup and drop-off points (Google Places autocomplete)
- Fare split and ratings
