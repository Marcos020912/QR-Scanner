import 'package:flutter/foundation.dart';

class LicenseClockGuard {
  DateTime? _lastTrustedWallClock;

  bool hasRollback(DateTime currentWallClock) {
    final previous = _lastTrustedWallClock;
    if (previous != null && currentWallClock.isBefore(previous)) {
      return true;
    }

    _lastTrustedWallClock = currentWallClock;
    return false;
  }

  @visibleForTesting
  void seed(DateTime trustedWallClock) {
    _lastTrustedWallClock = trustedWallClock;
  }
}
