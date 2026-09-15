import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

/// How this device is currently linked to the network.
enum LinkKind { none, wifi, mobile, other }

class LinkStatus {
  const LinkStatus(this.kind);

  final LinkKind kind;

  bool get hasWifi => kind == LinkKind.wifi;
  bool get hasAny => kind != LinkKind.none;
}

/// Pure mapping from connectivity_plus results to a [LinkKind].
LinkKind linkKindFromResults(List<ConnectivityResult> results) {
  if (results.contains(ConnectivityResult.wifi) ||
      results.contains(ConnectivityResult.ethernet) ||
      results.contains(ConnectivityResult.vpn)) {
    return LinkKind.wifi;
  }
  if (results.contains(ConnectivityResult.mobile)) {
    return LinkKind.mobile;
  }
  if (results.any((r) => r != ConnectivityResult.none)) {
    return LinkKind.other;
  }
  return LinkKind.none;
}

/// Watches the device link so the join screen can tell the player whether to
/// hop on WiFi or use the host's hotspot.
class ConnectivityWatcher {
  final ValueNotifier<LinkStatus> status =
      ValueNotifier<LinkStatus>(const LinkStatus(LinkKind.none));

  final Connectivity _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _sub;

  Future<void> start() async {
    try {
      _apply(await _connectivity.checkConnectivity());
      _sub = _connectivity.onConnectivityChanged.listen(_apply);
    } catch (_) {
      // Connectivity information unavailable: leave the status as "none".
    }
  }

  void _apply(List<ConnectivityResult> results) {
    status.value = LinkStatus(linkKindFromResults(results));
  }

  void dispose() {
    _sub?.cancel();
    _sub = null;
    status.dispose();
  }
}
