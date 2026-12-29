import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart' show Bidi;

import '../localization/app_language.dart';

final _han = RegExp(r'\p{Script=Han}', unicode: true);
final _kana = RegExp(
  r'[\p{Script=Hiragana}\p{Script=Katakana}]',
  unicode: true,
);
final _arabic = RegExp(r'\p{Script=Arabic}', unicode: true);
final _latin = RegExp(r'\p{Script=Latin}', unicode: true);

/// Free, offline first pass at source language detection.
///
/// Script alone settles Arabic and Chinese. Latin-script languages return null
/// and are detected by the server when a translation is requested.
AppLanguage? detectByScript(String text) {
  if (_kana.hasMatch(text)) return null;
  final han = _han.allMatches(text).length;
  final arabic = _arabic.allMatches(text).length;
  final latin = _latin.allMatches(text).length;
  // A Chinese character carries roughly as much as a short Latin word.
  if (han > 0 && han * 4 > latin && han > arabic) return AppLanguage.zh;
  if (arabic > latin && arabic > han) return AppLanguage.ar;
  return null;
}

/// Direction of a piece of user content, independent of the interface.
TextDirection contentDirection(String text) =>
    Bidi.detectRtlDirectionality(text) ? TextDirection.rtl : TextDirection.ltr;
