import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Draft explanations are for instructor review only and must never reach users.
void main() {
  final drafts = jsonDecode(File('tool/drafts/explanations_draft.json').readAsStringSync()) as Map<String, dynamic>;
  final items = (drafts['items'] as List).cast<Map<String, dynamic>>();
  final bankJson = jsonDecode(File('assets/questions/bank_he.json').readAsStringSync());
  final bank = ((bankJson is List ? bankJson : bankJson['questions']) as List).cast<Map<String, dynamic>>();

  test('50 drafts, all marked unapproved, all for real questions', () {
    expect(items, hasLength(50));
    final ids = {for (final q in bank) q['id']};
    for (final d in items) {
      expect(d['status'], 'לא מאושר');
      expect(ids, contains(d['id']));
      expect((d['draft_explanation'] as String).trim(), isNotEmpty);
    }
  });

  // Guard: until an instructor approves explanations, the bank ships none.
  // When approved ones are added, replace this check with an allow-list of approved ids.
  test('no draft is shipped: the bank has no explanations and tool/ is not an asset', () {
    for (final q in bank) {
      expect(q['explanation'] ?? '', isEmpty, reason: 'question ${q['id']}');
    }
    expect(File('pubspec.yaml').readAsStringSync(), isNot(contains('tool/')));
  });
}
