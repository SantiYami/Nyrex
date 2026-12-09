// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Money value object (`modules/finance.md` §1): integer minor units + ISO
/// currency code. No floating point anywhere in the domain.
library;

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

/// Currencies offered in the pickers (any ISO code is accepted in storage).
const kCurrencies = [
  'USD',
  'EUR',
  'GBP',
  'MXN',
  'COP',
  'ARS',
  'CLP',
  'PEN',
  'BRL',
  'CAD',
  'AUD',
  'JPY',
  'CHF',
];

/// Number of minor-unit digits of [currency] (`JPY` → 0, `USD` → 2).
int currencyDigits(String currency) {
  try {
    return NumberFormat.simpleCurrency(name: currency).decimalDigits ?? 2;
  } on Object {
    return 2;
  }
}

/// Symbol of [currency] (`USD` → `$`, `EUR` → `€`).
String currencySymbol(String currency) {
  try {
    return NumberFormat.simpleCurrency(name: currency).currencySymbol;
  } on Object {
    return currency;
  }
}

int _pow10(int n) {
  var r = 1;
  for (var i = 0; i < n; i++) {
    r *= 10;
  }
  return r;
}

/// Minor units in one major unit of [currency] (`USD` → 100).
int minorPerMajor(String currency) => _pow10(currencyDigits(currency));

/// Parses user input (`45`, `45.5`, `1,234.56`, `45,50`) into minor units.
/// The last `.` or `,` followed by 1..digits digits is the decimal mark;
/// every other separator is grouping. `null` when it is not a number.
int? parseMinor(String input, String currency) {
  final digits = currencyDigits(currency);
  var s = input.trim().replaceAll(RegExp(r'[\s$€£¥]'), '');
  if (s.isEmpty) return null;
  var negative = false;
  if (s.startsWith('-')) {
    negative = true;
    s = s.substring(1);
  }
  if (!RegExp(r'^[0-9.,]+$').hasMatch(s)) return null;
  var whole = s;
  var frac = '';
  final lastSep = s.lastIndexOf(RegExp('[.,]'));
  if (lastSep >= 0) {
    final tail = s.substring(lastSep + 1);
    if (digits > 0 && tail.isNotEmpty && tail.length <= digits) {
      whole = s.substring(0, lastSep);
      frac = tail;
    } else if (tail.length != 3) {
      return null; // `1.2345` is neither decimal nor grouping
    }
  }
  whole = whole.replaceAll(RegExp('[.,]'), '');
  if (whole.isEmpty) whole = '0';
  if (frac.contains(RegExp('[.,]'))) return null;
  final w = int.tryParse(whole);
  if (w == null) return null;
  final f = frac.isEmpty ? 0 : int.parse(frac.padRight(digits, '0'));
  final value = w * _pow10(digits) + f;
  return negative ? -value : value;
}

/// Formats minor units: `$1,234.56`, `-$45.00`, `+$10.00` (with [signed]).
/// [compact] drops the decimals when they are zero (`$50`).
String formatMinor(
  int minor,
  String currency, {
  bool signed = false,
  bool compact = false,
  String? locale,
}) {
  final digits = currencyDigits(currency);
  final per = _pow10(digits);
  final abs = minor.abs();
  final symbols = NumberFormat.decimalPattern(locale).symbols;
  final whole = NumberFormat.decimalPattern(locale).format(abs ~/ per);
  final fracValue = abs % per;
  final frac = digits == 0 || (compact && fracValue == 0)
      ? ''
      : '${symbols.DECIMAL_SEP}${fracValue.toString().padLeft(digits, '0')}';
  final sign = minor < 0 ? '-' : (signed && minor > 0 ? '+' : '');
  return '$sign${currencySymbol(currency)}$whole$frac';
}

/// Plain input text for an amount field (`4500` USD → `45.00`).
String minorToInput(int minor, String currency) {
  final digits = currencyDigits(currency);
  final per = _pow10(digits);
  final abs = minor.abs();
  final frac = digits == 0
      ? ''
      : '.${(abs % per).toString().padLeft(digits, '0')}';
  return '${minor < 0 ? '-' : ''}${abs ~/ per}$frac';
}

/// `numerator / denominator` as a whole percentage, rounded half up.
int percentOf(int numerator, int denominator) {
  if (denominator <= 0) return numerator > 0 ? 100 : 0;
  return (numerator * 100 + denominator ~/ 2) ~/ denominator;
}

/// Basis points (`1250`) → `12.5%`.
String formatBp(int bp) {
  final whole = bp ~/ 100;
  final frac = bp % 100;
  if (frac == 0) return '$whole%';
  final f = frac.toString().padLeft(2, '0').replaceFirst(RegExp(r'0$'), '');
  return '$whole.$f%';
}

/// `12.5` / `12,5` / `12.50%` → basis points. `null` when invalid.
int? parseBp(String input) {
  final s = input.trim().replaceAll('%', '').replaceAll(',', '.');
  if (s.isEmpty) return null;
  final m = RegExp(r'^(\d+)(?:\.(\d{1,2}))?$').firstMatch(s);
  if (m == null) return null;
  return int.parse(m[1]!) * 100 + int.parse((m[2] ?? '0').padRight(2, '0'));
}

/// An amount of money. Arithmetic only between equal currencies (D-014:
/// no conversion in v1).
@immutable
class Money {
  const Money(this.minor, this.currency);

  final int minor;
  final String currency;

  Money operator +(Money other) {
    assert(other.currency == currency, 'currency mismatch');
    return Money(minor + other.minor, currency);
  }

  Money operator -(Money other) {
    assert(other.currency == currency, 'currency mismatch');
    return Money(minor - other.minor, currency);
  }

  Money operator -() => Money(-minor, currency);

  bool get isNegative => minor < 0;

  String format({bool signed = false, bool compact = false}) =>
      formatMinor(minor, currency, signed: signed, compact: compact);

  @override
  bool operator ==(Object other) =>
      other is Money && other.minor == minor && other.currency == currency;

  @override
  int get hashCode => Object.hash(minor, currency);

  @override
  String toString() => format();
}
