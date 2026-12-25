import 'package:flutter/material.dart' as m;
import 'package:flutter/widgets.dart' hide RichText;
import '../../features/settings/data/models/vendor_security_settings.dart';
import '../../features/settings/data/vendor_settings_store.dart';
import 'translations.dart';

/// Text in the language the user picked (English, Hindi or Gujarati).
///
/// Use `tr('...')` for plain strings. [Text], [RichText], [Tooltip] and
/// [InputDecoration] below replace Flutter's own: they translate by themselves,
/// so files that show text import material with `hide` for these four.
///
/// Keys in `translations.dart` may hold `{}` for a value that changes
/// (`'{} items'`); a translation keeps the order, or numbers them: `{2} {1}`.
String tr(String english, [AppLanguage? language]) {
  final lang = language ?? VendorSettingsStore.instance.language;
  if (lang == AppLanguage.english || english.isEmpty) return english;
  final cache = _cache[lang == AppLanguage.hindi ? 0 : 1];
  final known = cache[english];
  if (known != null) return known;
  if (cache.length > 3000) cache.clear();
  return cache[english] =
      _find(english, lang == AppLanguage.hindi ? 0 : 1) ?? english;
}

/// A form check whose message is shown in the user's language.
String? Function(T?)? trError<T>(String? Function(T?)? check) {
  if (check == null) return null;
  return (value) {
    final message = check(value);
    return message == null ? null : tr(message);
  };
}

/// [span] with every piece of text translated.
InlineSpan trSpan(InlineSpan span) {
  if (span is! TextSpan) return span;
  return TextSpan(
    text: span.text == null ? null : tr(span.text!),
    children: span.children?.map(trSpan).toList(),
    style: span.style,
    recognizer: span.recognizer,
    mouseCursor: span.mouseCursor,
    onEnter: span.onEnter,
    onExit: span.onExit,
    semanticsLabel: span.semanticsLabel,
    locale: span.locale,
    spellOut: span.spellOut,
  );
}

final _cache = [<String, String>{}, <String, String>{}];

String? _find(String text, int i) {
  final exact = kTranslations[text];
  if (exact != null) return exact[i];
  final core = text.trim();
  if (core.isEmpty) return null;
  if (core.length != text.length) {
    final inner = _find(core, i);
    if (inner == null) return null;
    final start = text.indexOf(core);
    return text.substring(0, start) +
        inner +
        text.substring(start + core.length);
  }
  for (final t in _templates) {
    final found = t.apply(text, i);
    if (found != null) return found;
  }
  // "Label *" (required field marker).
  if (text.endsWith(' *')) {
    final head = kTranslations[text.substring(0, text.length - 2)];
    if (head != null) return '${head[i]} *';
  }
  // "One • Two · Three": each part alone.
  for (final dot in const [' • ', ' · ', '\n']) {
    if (!text.contains(dot)) continue;
    var any = false;
    final parts = text.split(dot).map((p) {
      final t = _find(p, i) ?? _date(p, i);
      if (t != null) any = true;
      return t ?? p;
    }).toList();
    if (any) return parts.join(dot);
  }
  // "Label (3)", "Label: value": the label, and the value when it is known.
  final m = RegExp(r'^(.*?)(\s*(?:\(|:|-\s)\s*)(.*)$').firstMatch(text);
  if (m != null) {
    final head = kTranslations[m.group(1)!.trim()];
    if (head != null) return '${head[i]}${m.group(2)}${_value(m.group(3)!, i)}';
  }
  return _date(text, i);
}

/// A value inside a sentence: a status, a label or a date is translated, a name
/// or a number stays.
String _value(String value, int i) =>
    kTranslations[value]?[i] ?? _date(value, i) ?? value;

const _dateWords = {
  'Mon': ['सोम', 'સોમ'],
  'Tue': ['मंगल', 'મંગળ'],
  'Wed': ['बुध', 'બુધ'],
  'Thu': ['गुरु', 'ગુરુ'],
  'Fri': ['शुक्र', 'શુક્ર'],
  'Sat': ['शनि', 'શનિ'],
  'Sun': ['रवि', 'રવિ'],
  'Jan': ['जन', 'જાન્યુ'],
  'Feb': ['फ़र', 'ફેબ્રુ'],
  'Mar': ['मार्च', 'માર્ચ'],
  'Apr': ['अप्रैल', 'એપ્રિલ'],
  'May': ['मई', 'મે'],
  'Jun': ['जून', 'જૂન'],
  'Jul': ['जुल', 'જુલાઈ'],
  'Aug': ['अग', 'ઑગ'],
  'Sep': ['सित', 'સપ્ટે'],
  'Oct': ['अक्टू', 'ઑક્ટો'],
  'Nov': ['नव', 'નવે'],
  'Dec': ['दिस', 'ડિસે'],
  'Today': ['आज', 'આજે'],
  'Tomorrow': ['कल', 'આવતીકાલે'],
  'Yesterday': ['कल', 'ગઈકાલે'],
};
final _word = RegExp('[A-Za-z]+');

/// "Thu, 24 Dec, 5:30 PM": only when nothing but a date is written.
String? _date(String text, int i) {
  if (!text.contains(RegExp(r'\d'))) return null;
  var any = false;
  for (final w in _word.allMatches(text)) {
    final word = w.group(0)!;
    if (_dateWords.containsKey(word)) {
      any = true;
    } else if (word != 'AM' && word != 'PM') {
      return null;
    }
  }
  if (!any) return null;
  return text.replaceAllMapped(
    _word,
    (w) => _dateWords[w.group(0)]?[i] ?? w.group(0)!,
  );
}

/// The keys with `{}`, the most exact first.
final List<_Template> _templates = [
  for (final e in kTranslations.entries)
    if (e.key.contains('{}')) _Template(e.key, e.value),
]..sort((a, b) => b.letters.compareTo(a.letters));

class _Template {
  _Template(this.key, this.to)
    : letters = key.replaceAll(RegExp('[^A-Za-z]'), '').length {
    final parts = key.split('{}');
    _longest = parts.reduce((a, b) => b.length > a.length ? b : a);
    // "{} in" must not turn a name into a sentence: it wants a number there.
    _strict = letters < 4 || letters == 4 && parts.first.isEmpty;
    final re = StringBuffer('^');
    for (var p = 0; p < parts.length; p++) {
      re.write(RegExp.escape(parts[p]));
      if (p == parts.length - 1) break;
      // The "s" of "item{}".
      final plural =
          RegExp(r'[a-z]$').hasMatch(parts[p]) &&
          !RegExp('^[a-z]').hasMatch(parts[p + 1]);
      re.write(plural ? '([a-z]{0,3})' : '(.*?)');
    }
    _re = RegExp('$re\$', dotAll: true);
  }

  final String key;
  final List<String> to;
  final int letters;
  late final String _longest;
  late final bool _strict;
  late final RegExp _re;

  String? apply(String text, int i) {
    if (!text.contains(_longest)) return null;
    final m = _re.firstMatch(text);
    if (m == null) return null;
    if (_strict &&
        !m.group(1)!.contains(RegExp(r'\d')) &&
        !kTranslations.containsKey(m.group(1))) {
      return null;
    }
    var next = 0;
    return to[i].replaceAllMapped(RegExp(r'\{(\d?)\}'), (hole) {
      final n = hole.group(1)!.isEmpty ? ++next : int.parse(hole.group(1)!);
      return n <= m.groupCount ? _value(m.group(n)!, i) : '';
    });
  }
}

/// Tells every [Text] below it to redraw when the language changes.
class LanguageScope extends InheritedWidget {
  const LanguageScope({super.key, required this.language, required super.child});

  final AppLanguage language;

  static AppLanguage of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LanguageScope>()?.language ??
      VendorSettingsStore.instance.language;

  @override
  bool updateShouldNotify(LanguageScope old) => old.language != language;
}

/// Drop-in replacement for Flutter's [m.Text] that translates its string.
class Text extends StatelessWidget {
  const Text(
    this.data, {
    super.key,
    this.style,
    this.strutStyle,
    this.textAlign,
    this.textDirection,
    this.locale,
    this.softWrap,
    this.overflow,
    this.textScaler,
    this.maxLines,
    this.semanticsLabel,
    this.textWidthBasis,
    this.textHeightBehavior,
    this.selectionColor,
  });

  final String data;
  final TextStyle? style;
  final StrutStyle? strutStyle;
  final TextAlign? textAlign;
  final TextDirection? textDirection;
  final Locale? locale;
  final bool? softWrap;
  final TextOverflow? overflow;
  final TextScaler? textScaler;
  final int? maxLines;
  final String? semanticsLabel;
  final TextWidthBasis? textWidthBasis;
  final TextHeightBehavior? textHeightBehavior;
  final Color? selectionColor;

  /// Rich text, each piece translated.
  static Widget rich(
    InlineSpan textSpan, {
    Key? key,
    TextStyle? style,
    TextAlign? textAlign,
    TextOverflow? overflow,
    int? maxLines,
    bool? softWrap,
  }) => m.Text.rich(
    trSpan(textSpan),
    key: key,
    style: style,
    textAlign: textAlign,
    overflow: overflow,
    maxLines: maxLines,
    softWrap: softWrap,
  );

  @override
  Widget build(BuildContext context) {
    return m.Text(
      tr(data, LanguageScope.of(context)),
      style: style,
      strutStyle: strutStyle,
      textAlign: textAlign,
      textDirection: textDirection,
      locale: locale,
      softWrap: softWrap,
      overflow: overflow,
      textScaler: textScaler,
      maxLines: maxLines,
      semanticsLabel: semanticsLabel,
      textWidthBasis: textWidthBasis,
      textHeightBehavior: textHeightBehavior,
      selectionColor: selectionColor,
    );
  }
}

/// Drop-in replacement for Flutter's [m.RichText] that translates its text.
class RichText extends m.RichText {
  RichText({
    super.key,
    required InlineSpan text,
    super.textAlign,
    super.textDirection,
    super.softWrap,
    super.overflow,
    super.textScaler,
    super.maxLines,
    super.strutStyle,
    super.textWidthBasis,
    super.textHeightBehavior,
  }) : super(text: trSpan(text));
}

/// Drop-in replacement for Flutter's [m.Tooltip] that translates its message.
class Tooltip extends m.Tooltip {
  const Tooltip({
    super.key,
    super.message,
    super.preferBelow,
    super.triggerMode,
    super.child,
  });

  @override
  String? get message => super.message == null ? null : tr(super.message!);
}

/// Drop-in replacement for Flutter's [m.InputDecoration]: label, hint, help and
/// error are translated.
class InputDecoration extends m.InputDecoration {
  const InputDecoration({
    super.icon,
    super.iconColor,
    super.label,
    super.labelText,
    super.labelStyle,
    super.floatingLabelStyle,
    super.helper,
    super.helperText,
    super.helperStyle,
    super.helperMaxLines,
    super.hintText,
    super.hint,
    super.hintStyle,
    super.hintTextDirection,
    super.hintMaxLines,
    super.hintFadeDuration,
    super.maintainHintSize,
    super.maintainLabelSize,
    super.error,
    super.errorText,
    super.errorStyle,
    super.errorMaxLines,
    super.floatingLabelBehavior,
    super.floatingLabelAlignment,
    super.isCollapsed,
    super.isDense,
    super.contentPadding,
    super.prefixIcon,
    super.prefixIconConstraints,
    super.prefix,
    super.prefixText,
    super.prefixStyle,
    super.prefixIconColor,
    super.suffixIcon,
    super.suffix,
    super.suffixText,
    super.suffixStyle,
    super.suffixIconColor,
    super.suffixIconConstraints,
    super.counter,
    super.counterText,
    super.counterStyle,
    super.filled,
    super.fillColor,
    super.focusColor,
    super.hoverColor,
    super.errorBorder,
    super.focusedBorder,
    super.focusedErrorBorder,
    super.disabledBorder,
    super.enabledBorder,
    super.border,
    super.enabled,
    super.semanticCounterText,
    super.alignLabelWithHint,
    super.constraints,
    super.visualDensity,
  });

  static String? _tr(String? text) => text == null ? null : tr(text);

  @override
  String? get labelText => _tr(super.labelText);
  @override
  String? get hintText => _tr(super.hintText);
  @override
  String? get helperText => _tr(super.helperText);
  @override
  String? get errorText => _tr(super.errorText);
}
