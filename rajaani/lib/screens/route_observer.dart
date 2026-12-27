import 'package:flutter/material.dart';

// A single shared RouteObserver, registered on MaterialApp in main.dart.
// Any screen that needs to know "I've become visible again because the
// screen on top of me was popped" (e.g. refreshing data after coming
// back from another screen, without a manual pull-to-refresh) mixes in
// RouteAware and subscribes to this instance — see HomeScreen for an
// example.
final RouteObserver<PageRoute> routeObserver = RouteObserver<PageRoute>();