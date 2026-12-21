import 'package:cuzdanim/insights.dart';
import 'package:cuzdanim/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('tr_TR'));

  group('buildInsights', () {
    test('24.000 TL altı gelirde hiçbir uyarı yok (aşırı harcamada bile)', () {
      final result = buildInsights(
        income: 23999,
        expense: 50000,
        expenseByCategory: {Category.alisveris: 20000},
        today: DateTime(2026, 12, 20),
      );
      expect(result, isEmpty);
    });

    test('tam 24.000 TL gelirde uyarılar devrede', () {
      final result = buildInsights(
        income: 24000,
        expense: 30000,
        expenseByCategory: const {},
      );
      expect(result, isNotEmpty);
    });

    test('gelir aşılınca kırmızı uyarı', () {
      final result = buildInsights(
        income: 30000,
        expense: 32000,
        expenseByCategory: const {},
      );
      expect(result.first.level, InsightLevel.danger);
      expect(result.first.title, 'Gelirini aştın');
    });

    test('%80 üzeri harcamada dikkat uyarısı, doğru Türkçe ekle', () {
      final result = buildInsights(
        income: 40000,
        expense: 34000,
        expenseByCategory: const {},
      );
      expect(result.single.level, InsightLevel.warning);
      expect(result.single.title, "Gelirinin %85'ini harcadın");
    });

    test('alışveriş %15\'i geçince uyarı, %25\'te tehlike', () {
      final warn = buildInsights(
        income: 40000,
        expense: 20000,
        expenseByCategory: {Category.alisveris: 7000},
      );
      expect(warn.single.title, 'Alışverişe dikkat');
      expect(warn.single.level, InsightLevel.warning);
      expect(warn.single.message, contains("%18'ini"));

      final danger = buildInsights(
        income: 40000,
        expense: 20000,
        expenseByCategory: {Category.alisveris: 11000},
      );
      expect(danger.single.title, 'Çok fazla alışveriş yaptın');
      expect(danger.single.level, InsightLevel.danger);
    });

    test('hız tahmini: değişken harcamalar hızlıysa uyarır', () {
      final result = buildInsights(
        income: 30000,
        expense: 15000,
        expenseByCategory: {Category.market: 15000},
        today: DateTime(2026, 12, 10),
      );
      expect(result.single.title, 'Bu hızla gelirini aşabilirsin');
    });

    test('hız tahmini: ay başında ödenen kira yanlış alarm vermez', () {
      // 8 Aralık: 15.000 kira + 2.000 market. Kira tekrar ödenmeyeceği için
      // tahmin 15.000 + 2.000/8*31 ≈ 22.750 < 40.000 olmalı.
      final result = buildInsights(
        income: 40000,
        expense: 17000,
        expenseByCategory: {Category.kira: 15000, Category.market: 2000},
        today: DateTime(2026, 12, 8),
      );
      expect(result.where((i) => i.title.contains('hızla')), isEmpty);
    });

    test('hız tahmini ayın ilk günlerinde yapılmaz', () {
      final result = buildInsights(
        income: 30000,
        expense: 10000,
        expenseByCategory: {Category.market: 10000},
        today: DateTime(2026, 12, kProjectionMinDay - 1),
      );
      expect(result.where((i) => i.title.contains('hızla')), isEmpty);
    });

    test('düşük harcamada olumlu mesaj', () {
      final result = buildInsights(
        income: 50000,
        expense: 10000,
        expenseByCategory: {Category.market: 10000},
      );
      expect(result.single.level, InsightLevel.good);
      expect(result.single.message, contains("%20'sini"));
    });
  });

  test('projectMonthEnd sabit giderleri bir kez sayar', () {
    final p = projectMonthEnd(
      expenseByCategory: {Category.kira: 10000, Category.market: 1000},
      today: DateTime(2026, 12, 10), // Aralık 31 gün
    );
    expect(p, 10000 + 1000 / 10 * 31);
  });
}
