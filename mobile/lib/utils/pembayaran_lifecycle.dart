import 'dart:async';

import 'package:flutter/widgets.dart';

class PembayaranLifecycleController with WidgetsBindingObserver {
  PembayaranLifecycleController({
    required DateTime Function() nowProvider,
    required this.isDisposedOrUnmounted,
    required this.hasPendingPayment,
    required this.getExpiresAt,
    required this.onSecondsChanged,
    required this.onExpired,
    required this.onPollStatus,
  }) : _nowProvider = nowProvider;

  final DateTime Function() _nowProvider;
  final bool Function() isDisposedOrUnmounted;
  final bool Function() hasPendingPayment;
  final DateTime? Function() getExpiresAt;
  final ValueChanged<int> onSecondsChanged;
  final Future<void> Function() onExpired;
  final Future<void> Function() onPollStatus;

  Timer? _countdownTimer;
  Timer? _pollingTimer;
  bool _attached = false;
  bool _isResumed = true;

  void attach() {
    if (_attached) return;
    _attached = true;
    WidgetsBinding.instance.addObserver(this);
  }

  void dispose() {
    if (_attached) {
      WidgetsBinding.instance.removeObserver(this);
      _attached = false;
    }
    stopTimers();
  }

  void stopTimers() {
    _countdownTimer?.cancel();
    _countdownTimer = null;
    _pollingTimer?.cancel();
    _pollingTimer = null;
  }

  int computeSecondsLeft(DateTime expiresAt) {
    final diff =
        expiresAt.toUtc().difference(_nowProvider().toUtc()).inSeconds;
    return diff > 0 ? diff : 0;
  }

  void syncCountdown() {
    _countdownTimer?.cancel();
    _countdownTimer = null;

    final expiresAt = getExpiresAt();
    if (expiresAt == null || !hasPendingPayment()) {
      if (!isDisposedOrUnmounted()) onSecondsChanged(0);
      return;
    }

    final remaining = computeSecondsLeft(expiresAt);
    if (!isDisposedOrUnmounted()) onSecondsChanged(remaining);

    if (remaining <= 0) {
      unawaited(onExpired());
      return;
    }

    if (!_isResumed) return;

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (isDisposedOrUnmounted()) {
        _countdownTimer?.cancel();
        return;
      }
      final currentExpires = getExpiresAt();
      if (currentExpires == null || !hasPendingPayment()) {
        _countdownTimer?.cancel();
        return;
      }
      final nextSeconds = computeSecondsLeft(currentExpires);
      onSecondsChanged(nextSeconds);
      if (nextSeconds <= 0) {
        _countdownTimer?.cancel();
        unawaited(onExpired());
      }
    });
  }

  void startPollingIfNeeded() {
    _pollingTimer?.cancel();
    _pollingTimer = null;

    if (!_isResumed || !hasPendingPayment()) return;

    _pollingTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (isDisposedOrUnmounted()) {
        _pollingTimer?.cancel();
        return;
      }
      unawaited(onPollStatus());
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _isResumed = false;
      stopTimers();
      return;
    }

    if (state == AppLifecycleState.resumed) {
      _isResumed = true;
      syncCountdown();
      if (hasPendingPayment()) {
        unawaited(onPollStatus());
        startPollingIfNeeded();
      }
    }
  }
}
