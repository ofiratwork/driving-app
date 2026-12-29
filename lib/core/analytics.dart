import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Product analytics.
abstract class Analytics {
  void log(String event, [Map<String, Object?> params = const {}]);
}

/// Prints events to the console. Used when no PostHog key is set.
class DebugAnalytics implements Analytics {
  @override
  void log(String event, [Map<String, Object?> params = const {}]) => debugPrint('[analytics] $event $params');
}

/// Sends anonymous events to PostHog's capture API over plain HTTP, so it
/// works the same on web, Android and iOS with no native setup.
///
/// No personal data is sent: the user is a random id kept on the device, and
/// `$process_person_profile: false` tells PostHog not to build a profile.
/// Failures are swallowed: analytics must never break the app.
class PostHogAnalytics implements Analytics {
  PostHogAnalytics({
    required this.apiKey,
    required this.host,
    required this.distinctId,
    http.Client? client,
  }) : _client = client ?? http.Client();

  final String apiKey;
  final String host;
  final String distinctId;
  final http.Client _client;

  /// Builds the request body for one event. Public for tests.
  Map<String, Object?> payload(String event, Map<String, Object?> params, DateTime now) => {
        'api_key': apiKey,
        'event': event,
        'distinct_id': distinctId,
        'timestamp': now.toUtc().toIso8601String(),
        'properties': {
          ...params,
          'distinct_id': distinctId,
          r'$process_person_profile': false,
          'platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
        },
      };

  @override
  void log(String event, [Map<String, Object?> params = const {}]) {
    debugPrint('[analytics] $event $params');
    final body = jsonEncode(payload(event, params, DateTime.now()));
    unawaited(_client
        .post(Uri.parse('${host.endsWith('/') ? host.substring(0, host.length - 1) : host}/i/v0/e/'), headers: const {'Content-Type': 'application/json'}, body: body)
        .then<void>((r) {
      if (r.statusCode >= 300) debugPrint('[analytics] $event rejected: ${r.statusCode}');
    }, onError: (Object e) => debugPrint('[analytics] $event failed: $e')));
  }
}

/// A random id for this install, created once and kept in [prefs].
String anonymousId(SharedPreferences prefs) {
  const key = 'analytics.anonymousId';
  final existing = prefs.getString(key);
  if (existing != null && existing.isNotEmpty) return existing;
  final rnd = Random.secure();
  final id = List.generate(16, (_) => rnd.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  prefs.setString(key, id);
  return id;
}
