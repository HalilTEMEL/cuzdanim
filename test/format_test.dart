import 'package:cuzdanim/amount_input.dart';
import 'package:cuzdanim/format.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('tr_TR'));

  group('Türkçe yüzde ekleri', () {
    test('iyelik eki (%56\'sı)', () {
      const expected = {
        0: "%0'ı",
        1: "%1'i",
        2: "%2'si",
        3: "%3'ü",
        6: "%6'sı",
        9: "%9'u",
        10: "%10'u",
        17: "%17'si",
        20: "%20'si",
        40: "%40'ı",
        50: "%50'si",
        56: "%56'sı",
        60: "%60'ı",
        85: "%85'i",
        90: "%90'ı",
        100: "%100'ü",
      };
      expected.forEach((n, text) => expect(percentOf(n), text, reason: '$n'));
    });

    test('belirtme eki (%85\'ini)', () {
      expect(percentOfAcc(85), "%85'ini");
      expect(percentOfAcc(17), "%17'sini");
      expect(percentOfAcc(56), "%56'sını");
      expect(percentOfAcc(9), "%9'unu");
      expect(percentOfAcc(100), "%100'ünü");
    });
  });

  test('göreli gün etiketleri', () {
    final now = DateTime(2026, 12, 20, 15);
    expect(formatRelativeDay(DateTime(2026, 12, 20, 1), now: now), 'Bugün');
    expect(formatRelativeDay(DateTime(2026, 12, 19, 23), now: now), 'Dün');
    expect(formatRelativeDay(DateTime(2026, 12, 18), now: now), '18 Aralık Cuma');
  });

  test('para biçimi', () {
    expect(formatMoney(1234.5), '₺1.234,50');
    expect(formatMoneyShort(24000), '₺24.000');
  });

  group('AmountInput (tuş takımı)', () {
    AmountInput type(String keys) =>
        keys.split('').fold(const AmountInput(), (a, k) => a.press(k));

    test('rakam ve virgül', () {
      expect(type('1250').display, '1.250');
      expect(type('1250').value, 1250);
      expect(type('1250,5').display, '1.250,5');
      expect(type('1250,55').value, 1250.55);
    });

    test('kurallar: tek virgül, 2 ondalık, baştaki sıfır', () {
      expect(type('12,,3').raw, '12,3');
      expect(type('1,234').raw, '1,23');
      expect(type(',5').raw, '0,5');
      expect(type('007').raw, '7');
      expect(type('1234567890').raw, '123456789'); // en fazla 9 hane
    });

    test('silme', () {
      expect(type('125').backspace().raw, '12');
      expect(const AmountInput().backspace().raw, '');
      expect(const AmountInput().value, 0);
      expect(type('12,').value, 12);
    });

    test('var olan tutardan başlatma', () {
      expect(AmountInput.fromValue(1250).raw, '1250');
      expect(AmountInput.fromValue(1250.5).raw, '1250,5');
      expect(AmountInput.fromValue(1250.05).raw, '1250,05');
      expect(AmountInput.fromValue(0.1 + 0.2).raw, '0,3');
    });
  });
}
