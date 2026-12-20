// Converts the Ministry of Transport theory bank (data.gov.il dataset "tqhe",
// Hebrew resource bf7cb748-f220-474b-a4d5-2d59f93db28d) into the app's format.
//
// Download (in a browser):
//   https://data.gov.il/api/3/action/datastore_search?resource_id=bf7cb748-f220-474b-a4d5-2d59f93db28d&limit=5000
// Then run:
//   dart run tool/import_bank.dart tqhe.json assets/questions/bank_he.json [licenceClass=B]
import 'dart:convert';
import 'dart:io';

final _li = RegExp(r'<li>(.*?)</li>', dotAll: true);
final _tags = RegExp(r'<[^>]+>');
final _img = RegExp(r'<img[^>]+src="([^"]+)"');
final _classes = RegExp(r'«([^»]+)»');
final _numbered = RegExp(r'^\s*(\d+)\.\s*');

String clean(String html) => html
    .replaceAll(_tags, '')
    .replaceAll('&quot;', '"')
    .replaceAll('&#39;', "'")
    .replaceAll('&amp;', '&')
    .replaceAll('&nbsp;', ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// Some records use the Cyrillic letter В instead of Latin B.
String normClass(String c) => c.trim().replaceAll('В', 'B');

Map<String, dynamic>? convert(Map<String, dynamic> r, String licence) {
  final html = r['description4'] as String;
  final classes = [for (final m in _classes.allMatches(html)) normClass(m.group(1)!)];
  if (!classes.contains(licence)) return null;
  final items = _li.allMatches(html).map((m) => m.group(1)!).toList();
  if (items.length != 4) throw FormatException('Record ${r['_id']}: ${items.length} answers');
  final correct = items.indexWhere((s) => s.contains('correctAnswer'));
  if (correct < 0) throw FormatException('Record ${r['_id']}: no correct answer');
  final title = (r['title2'] as String).trim();
  final num = _numbered.firstMatch(title)?.group(1);
  if (num == null) throw FormatException('Record ${r['_id']}: no question number in "$title"');
  return {
    'id': num,
    'text': clean(title.replaceFirst(_numbered, '')),
    'options': [for (final s in items) clean(s)],
    'correct': correct,
    'explanation': '',
    'topic': (r['category'] as String).trim(),
    if (_img.firstMatch(html) case final m?) 'image': m.group(1),
  };
}

void main(List<String> args) {
  if (args.length < 2) {
    stderr.writeln('usage: dart run tool/import_bank.dart <tqhe.json> <out.json> [licenceClass]');
    exit(64);
  }
  final licence = args.length > 2 ? args[2] : 'B';
  final raw = jsonDecode(File(args[0]).readAsStringSync()) as Map<String, dynamic>;
  final records = (raw['result']['records'] as List).cast<Map<String, dynamic>>();
  final out = <Map<String, dynamic>>[];
  final seen = <String>{};
  for (final r in records) {
    final q = convert(r, licence);
    if (q == null) continue;
    if (!seen.add(q['id'] as String)) throw FormatException('Duplicate question ${q['id']}');
    out.add(q);
  }
  out.sort((a, b) => (a['id'] as String).compareTo(b['id'] as String));
  final bank = {
    'source': 'mot-tqhe',
    'licence': licence,
    'attribution': 'מקור השאלות: מאגר השאלות של משרד התחבורה, data.gov.il',
    'questions': out,
  };
  File(args[1]).writeAsStringSync(const JsonEncoder.withIndent(' ').convert(bank));
  stdout.writeln('Wrote ${out.length} questions for class $licence '
      '(${out.where((q) => q.containsKey('image')).length} with images) to ${args[1]}');
}
