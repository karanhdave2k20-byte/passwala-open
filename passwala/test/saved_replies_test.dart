import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:passwala/services/saved_replies.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<String> _get(String key, Future<String> Function() load) =>
    SavedReplies.get(
      key,
      load: load,
      dataOf: (r) => r == 'failed' ? null : {'v': r},
      saved: (d) => d['v'] as String,
    );

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await SavedReplies.clear();
  });

  testWidgets('a quick server is always shown directly', (t) async {
    expect(await _get('a', () async => 'one'), 'one');
    expect(await _get('a', () async => 'two'), 'two');
  });

  testWidgets('a sleeping server: saved list first, then the real one', (
    t,
  ) async {
    await _get('b', () async => 'old');
    final slow = Completer<String>();
    String? shown;
    unawaited(_get('b', () => slow.future).then((v) => shown = v));
    await t.pump(const Duration(milliseconds: 500));
    expect(shown, isNull);
    await t.pump(SavedReplies.patience);
    await t.pump();
    expect(shown, 'old');

    final before = SavedReplies.fresh.value;
    slow.complete('new');
    await t.pump();
    expect(SavedReplies.fresh.value, before + 1);
    // The reload gets the real answer without asking again.
    expect(await _get('b', () async => fail('asked twice')), 'new');
  });

  testWidgets('nothing saved: waits for the server, errors come through', (
    t,
  ) async {
    final slow = Completer<String>();
    String? shown;
    unawaited(_get('c', () => slow.future).then((v) => shown = v));
    await t.pump(const Duration(seconds: 5));
    expect(shown, isNull);
    slow.complete('failed');
    await t.pump();
    expect(shown, 'failed');
  });
}
