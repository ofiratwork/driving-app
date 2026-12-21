import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sivuv/core/analytics.dart';

void main() {
  test('PostHog event is anonymous and goes to the capture endpoint', () async {
    final requests = <http.Request>[];
    final client = MockClient((r) async {
      requests.add(r);
      return http.Response('{"status": "Ok"}', 200);
    });
    final a = PostHogAnalytics(apiKey: 'phc_test', host: 'https://eu.i.posthog.com', distinctId: 'abc', client: client);

    a.log('practical_pack_waitlist', {'source': 'home'});
    await Future<void>.delayed(Duration.zero);

    expect(requests, hasLength(1));
    expect(requests.single.url.toString(), 'https://eu.i.posthog.com/i/v0/e/');
    final body = jsonDecode(requests.single.body) as Map<String, dynamic>;
    expect(body['api_key'], 'phc_test');
    expect(body['event'], 'practical_pack_waitlist');
    expect(body['distinct_id'], 'abc');
    final props = body['properties'] as Map<String, dynamic>;
    expect(props['source'], 'home');
    expect(props[r'$process_person_profile'], false);
  });

  test('a failing network never throws', () async {
    final client = MockClient((r) async => throw Exception('offline'));
    final a = PostHogAnalytics(apiKey: 'k', host: 'https://eu.i.posthog.com', distinctId: 'x', client: client);
    a.log('app_open');
    await Future<void>.delayed(Duration.zero);
  });

  test('anonymous id is created once and then reused', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final id = anonymousId(prefs);
    expect(id, hasLength(32));
    expect(anonymousId(prefs), id);
  });
}
