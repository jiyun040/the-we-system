import 'dart:async';

import 'package:flutter/widgets.dart';

class ForegroundRefreshTimer {
  ForegroundRefreshTimer({required this.interval, required this.onRefresh}) {
    _listener = AppLifecycleListener(onStateChange: _handleStateChange);
    final state = WidgetsBinding.instance.lifecycleState;
    if (state == null || _isVisible(state)) _startPeriodic();
  }

  final Duration interval;
  final VoidCallback onRefresh;

  late final AppLifecycleListener _listener;
  Timer? _periodic;
  Timer? _staleTimer;
  bool _missedRefresh = false;

  static bool _isVisible(AppLifecycleState state) =>
      state == AppLifecycleState.resumed || state == AppLifecycleState.inactive;

  void _handleStateChange(AppLifecycleState state) {
    if (_isVisible(state)) {
      if (_periodic != null) return;
      _staleTimer?.cancel();
      _staleTimer = null;
      if (_missedRefresh) {
        _missedRefresh = false;
        onRefresh();
      }
      _startPeriodic();
      return;
    }
    if (_periodic == null) return;
    _periodic!.cancel();
    _periodic = null;
    _staleTimer?.cancel();
    _staleTimer = Timer(interval, () => _missedRefresh = true);
  }

  void _startPeriodic() {
    _periodic = Timer.periodic(interval, (_) => onRefresh());
  }

  void dispose() {
    _periodic?.cancel();
    _staleTimer?.cancel();
    _listener.dispose();
  }
}
