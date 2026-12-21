import 'package:intl/intl.dart';

final _money = NumberFormat.currency(locale: 'tr_TR', symbol: '₺', decimalDigits: 2);
final _moneyShort = NumberFormat.currency(locale: 'tr_TR', symbol: '₺', decimalDigits: 0);
final _compact = NumberFormat.compact(locale: 'tr_TR');
final _grouped = NumberFormat.decimalPattern('tr_TR');

/// ₺1.234,50
String formatMoney(double value) => _money.format(value);

/// ₺1.235
String formatMoneyShort(double value) => _moneyShort.format(value);

/// 12 B, 1,2 Mn (grafik eksenleri için)
String formatCompact(double value) => _compact.format(value);

/// 1250 → 1.250
String formatGrouped(int value) => _grouped.format(value);

/// Aralık 2026
String formatMonth(DateTime d) => DateFormat('MMMM y', 'tr_TR').format(d);

/// Ara
String formatMonthShort(DateTime d) => DateFormat('MMM', 'tr_TR').format(d);

/// 20 Ara 2026
String formatDate(DateTime d) => DateFormat('d MMM y', 'tr_TR').format(d);

/// 20 Ara
String formatDayMonth(DateTime d) => DateFormat('d MMM', 'tr_TR').format(d);

/// Pazar
String formatWeekday(DateTime d) => DateFormat('EEEE', 'tr_TR').format(d);

/// 20 Aralık Pazar
String formatLongDay(DateTime d) => DateFormat('d MMMM EEEE', 'tr_TR').format(d);

/// "Bugün", "Dün" ya da "18 Aralık Cuma"
String formatRelativeDay(DateTime d, {DateTime? now}) {
  final today = _dateOnly(now ?? DateTime.now());
  final diff = today.difference(_dateOnly(d)).inDays;
  if (diff == 0) return 'Bugün';
  if (diff == 1) return 'Dün';
  return formatLongDay(d);
}

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

// ---------------------------------------------------------------------------
// Türkçe sayı ekleri: "%56'sı", "%85'ini", "%17'sini" ...
// ---------------------------------------------------------------------------

/// Sayının okunuşundaki son kelimeye göre (sesliyle bitiyor mu, ek ünlüsü).
(bool, String) _lastWord(int n) {
  n = n.abs();
  if (n == 0) return (false, 'ı'); // sıfır
  const ones = {
    1: (false, 'i'), // bir
    2: (true, 'i'), // iki
    3: (false, 'ü'), // üç
    4: (false, 'ü'), // dört
    5: (false, 'i'), // beş
    6: (true, 'ı'), // altı
    7: (true, 'i'), // yedi
    8: (false, 'i'), // sekiz
    9: (false, 'u'), // dokuz
  };
  const tens = {
    1: (false, 'u'), // on
    2: (true, 'i'), // yirmi
    3: (false, 'u'), // otuz
    4: (false, 'ı'), // kırk
    5: (true, 'i'), // elli
    6: (false, 'ı'), // altmış
    7: (false, 'i'), // yetmiş
    8: (false, 'i'), // seksen
    9: (false, 'ı'), // doksan
  };
  if (n % 10 != 0) return ones[n % 10]!;
  if (n % 100 != 0) return tens[(n ~/ 10) % 10]!;
  if (n % 1000 != 0) return (false, 'ü'); // yüz
  return (false, 'i'); // bin
}

/// Yüzde + iyelik eki: `percentOf(56)` → "%56'sı"
String percentOf(int n) {
  final (vowelEnd, v) = _lastWord(n);
  return "%$n'${vowelEnd ? 's' : ''}$v";
}

/// Yüzde + belirtme eki: `percentOfAcc(85)` → "%85'ini"
String percentOfAcc(int n) => '${percentOf(n)}n${_lastWord(n).$2}';
