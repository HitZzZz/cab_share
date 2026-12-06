import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// AdMob ad unit IDs.
///
/// Android uses the real Cab Share units. iOS still uses Google's TEST unit:
/// add an iOS app in AdMob and put its IDs here and in Info.plist.
class AdIds {
  static String get banner => Platform.isAndroid
      ? 'ca-app-pub-3577606735220194/5833408344' // Android home banner (real)
      : 'ca-app-pub-3940256099942544/2435281174'; // iOS adaptive banner (test)
}

/// Devices that always get test ads, even with real ad units, so tapping
/// ads while testing can't get the AdMob account suspended. Find a device's
/// ID in the log line "Use RequestConfiguration.Builder().setTestDeviceIds".
const _testDeviceIds = [
  '7DD561CFEC999E3EAE057D0927CD7C0C', // developer phone (AIN065)
];

/// Asks for ad consent where the law requires it (EEA, UK, Switzerland),
/// then starts the Mobile Ads SDK. [ready] turns true once ads may load.
class AdsService {
  AdsService._();
  static final instance = AdsService._();

  final ready = ValueNotifier<bool>(false);
  final privacyOptionsRequired = ValueNotifier<bool>(false);
  bool _started = false;

  bool get _supported => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  /// Safe to call more than once; runs once.
  Future<void> init() async {
    if (_started || !_supported) return;
    _started = true;

    final done = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () =>
          ConsentForm.loadAndShowConsentFormIfRequired((_) => done.complete()),
      (_) => done.complete(), // offline etc.: fall back to what was stored
    );
    await done.future;

    privacyOptionsRequired.value = await ConsentInformation.instance
            .getPrivacyOptionsRequirementStatus() ==
        PrivacyOptionsRequirementStatus.required;

    if (await ConsentInformation.instance.canRequestAds()) {
      await _startSdk();
    }
  }

  /// Lets the user change their ad consent later (shown in the account sheet
  /// only where it is required).
  Future<void> showPrivacyOptions() async {
    final done = Completer<void>();
    ConsentForm.showPrivacyOptionsForm((_) => done.complete());
    await done.future;
    if (!ready.value && await ConsentInformation.instance.canRequestAds()) {
      await _startSdk();
    }
  }

  Future<void> _startSdk() async {
    await MobileAds.instance.updateRequestConfiguration(
      RequestConfiguration(testDeviceIds: _testDeviceIds),
    );
    await MobileAds.instance.initialize();
    ready.value = true;
  }
}
