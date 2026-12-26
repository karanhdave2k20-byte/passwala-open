import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The last good answer of each list, kept on the phone.
///
/// The server can need up to a minute to wake. A list then shows its saved
/// answer after [patience] instead of an empty page, and is loaded again as
/// soon as the real answer arrives (see [ReloadWhenFresh]). A server that
/// answers in time is always shown directly. The same file is in both apps.
class SavedReplies {
  static const patience = Duration(milliseconds: 1200);
  static const _prefix = 'reply:';
  static const _biggest = 60000; // characters of one saved answer
  static const _lateFor = Duration(seconds: 15);

  /// Goes up when a real answer came after a saved one was shown.
  static final ValueNotifier<int> fresh = ValueNotifier(0);

  static final _late = <String, (DateTime, Map<String, dynamic>)>{};

  static Future<Map<String, dynamic>?> _read(String key) async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString('$_prefix$key');
      return raw == null ? null : jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  static Future<void> _save(String key, Map<String, dynamic> data) async {
    try {
      final raw = jsonEncode(data);
      if (raw.length > _biggest) return;
      await (await SharedPreferences.getInstance()).setString('$_prefix$key', raw);
    } catch (_) {}
  }

  /// Forgets everything (logout, or after a change that makes lists old).
  static Future<void> clear() async {
    _late.clear();
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final k in prefs.getKeys().where((k) => k.startsWith(_prefix)).toList()) {
        await prefs.remove(k);
      }
    } catch (_) {}
  }

  /// Runs [load]; [dataOf] gives the answer to keep, or null when it failed.
  /// [saved] turns a kept answer back into a result.
  static Future<T> get<T>(
    String key, {
    required Future<T> Function() load,
    required Map<String, dynamic>? Function(T) dataOf,
    required T Function(Map<String, dynamic>) saved,
  }) {
    final ready = _late[key];
    if (ready != null && DateTime.now().difference(ready.$1) < _lateFor) {
      return Future.value(saved(ready.$2));
    }
    final out = Completer<T>();
    final timer = Timer(patience, () async {
      final old = await _read(key);
      if (old != null && !out.isCompleted) out.complete(saved(old));
    });
    load().then(
      (r) {
        timer.cancel();
        final data = dataOf(r);
        if (data != null) unawaited(_save(key, data));
        if (!out.isCompleted) {
          out.complete(r);
        } else if (data != null) {
          _late[key] = (DateTime.now(), data);
          fresh.value++;
        }
      },
      onError: (Object e, StackTrace s) {
        timer.cancel();
        if (!out.isCompleted) out.completeError(e, s);
      },
    );
    return out.future;
  }
}

/// A page whose lists may first show a saved answer: loads them once more when
/// the real one has arrived.
mixin ReloadWhenFresh<T extends StatefulWidget> on State<T> {
  Timer? _soon;

  void reloadFresh();

  @override
  void initState() {
    super.initState();
    SavedReplies.fresh.addListener(_onFresh);
  }

  // Several lists answer together: one reload for all of them.
  void _onFresh() {
    _soon?.cancel();
    _soon = Timer(const Duration(milliseconds: 250), () {
      if (mounted) reloadFresh();
    });
  }

  @override
  void dispose() {
    _soon?.cancel();
    SavedReplies.fresh.removeListener(_onFresh);
    super.dispose();
  }
}
