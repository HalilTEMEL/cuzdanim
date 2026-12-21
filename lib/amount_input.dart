import 'format.dart';

/// Özel tuş takımıyla girilen tutarı tutan değişmez değer.
///
/// İçeride ham metin olarak saklanır ("1250,5"); en fazla 9 tam hane,
/// tek virgül ve virgülden sonra en fazla 2 hane kabul edilir.
class AmountInput {
  const AmountInput([this.raw = '']);

  /// Var olan bir tutardan başlat (düzenleme için).
  factory AmountInput.fromValue(double value) {
    final cents = (value * 100).round();
    final whole = cents ~/ 100;
    final frac = cents % 100;
    if (frac == 0) return AmountInput('$whole');
    final f = frac.toString().padLeft(2, '0');
    return AmountInput('$whole,${f.endsWith('0') ? f[0] : f}');
  }

  static const maxWholeDigits = 9;

  final String raw;

  bool get isEmpty => raw.isEmpty;

  double get value {
    if (raw.isEmpty) return 0;
    var s = raw.replaceAll(',', '.');
    if (s.endsWith('.')) s = s.substring(0, s.length - 1);
    return double.tryParse(s) ?? 0;
  }

  /// Bir rakam ya da virgül ekler; kural dışıysa aynı değeri döndürür.
  AmountInput press(String key) {
    if (key == ',') {
      if (raw.contains(',')) return this;
      return AmountInput(raw.isEmpty ? '0,' : '$raw,');
    }
    if (key.length != 1 || !'0123456789'.contains(key)) return this;

    final comma = raw.indexOf(',');
    if (comma >= 0) {
      if (raw.length - comma - 1 >= 2) return this;
      return AmountInput('$raw$key');
    }
    if (raw == '0') return AmountInput(key == '0' ? '0' : key);
    if (raw.length >= maxWholeDigits) return this;
    return AmountInput('$raw$key');
  }

  AmountInput backspace() =>
      raw.isEmpty ? this : AmountInput(raw.substring(0, raw.length - 1));

  /// Ekranda gösterilecek hali: "1.250,5"
  String get display {
    if (raw.isEmpty) return '0';
    final parts = raw.split(',');
    final whole = formatGrouped(int.parse(parts[0]));
    return parts.length == 1 ? whole : '$whole,${parts[1]}';
  }
}
