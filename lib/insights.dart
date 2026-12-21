import 'package:flutter/material.dart';

import 'format.dart';
import 'models.dart';

/// Bu tutarın altındaki aylık gelirlerde hiçbir uyarı ya da öneri gösterilmez.
const double kWarningIncomeThreshold = 24000;

/// Ay sonu tahmini en erken bu günden itibaren yapılır (az veriyle yanlış alarm olmasın).
const int kProjectionMinDay = 7;

enum InsightLevel { good, warning, danger }

class Insight {
  const Insight({
    required this.level,
    required this.title,
    required this.message,
    required this.icon,
  });

  final InsightLevel level;
  final String title;
  final String message;
  final IconData icon;
}

/// Kategori bazında, gelire oranla "çok" sayılan sınırlar: (uyarı, tehlike).
const Map<Category, (double, double)> kCategoryLimits = {
  Category.alisveris: (0.15, 0.25),
  Category.yemeIcme: (0.15, 0.22),
  Category.eglence: (0.10, 0.18),
};

/// Ay sonunda toplam harcamanın ne olacağını tahmin eder.
///
/// Sabit giderler (kira, fatura...) bir kez ödendiği için olduğu gibi alınır;
/// sadece değişken harcamalar günlük hıza göre ay sonuna taşınır.
double projectMonthEnd({
  required Map<Category, double> expenseByCategory,
  required DateTime today,
}) {
  var fixed = 0.0;
  var variable = 0.0;
  for (final e in expenseByCategory.entries) {
    if (e.key.isFixed) {
      fixed += e.value;
    } else {
      variable += e.value;
    }
  }
  final days = DateUtils.getDaysInMonth(today.year, today.month);
  return fixed + variable / today.day * days;
}

/// Seçili ayın gelir/gider durumuna göre ana ekran uyarılarını üretir.
///
/// [today] sadece içinde bulunulan ay için verilir; ay sonu tahmini yapılır.
List<Insight> buildInsights({
  required double income,
  required double expense,
  required Map<Category, double> expenseByCategory,
  DateTime? today,
}) {
  if (income < kWarningIncomeThreshold) return const [];

  final insights = <Insight>[];
  final ratio = expense / income;
  final percent = (ratio * 100).round();

  if (ratio >= 1) {
    insights.add(Insight(
      level: InsightLevel.danger,
      title: 'Gelirini aştın',
      message: 'Bu ay gelirinden ${formatMoney(expense - income)} fazla harcadın. '
          'Zorunlu olmayan harcamaları ay sonuna kadar ertelemeyi düşün.',
      icon: Icons.error_rounded,
    ));
  } else if (ratio >= 0.8) {
    insights.add(Insight(
      level: InsightLevel.warning,
      title: 'Gelirinin ${percentOfAcc(percent)} harcadın',
      message: 'Ay sonuna kadar dikkatli ol, kalan bütçen ${formatMoney(income - expense)}.',
      icon: Icons.warning_amber_rounded,
    ));
  } else if (today != null && expense > 0 && today.day >= kProjectionMinDay) {
    final projected = projectMonthEnd(
      expenseByCategory: expenseByCategory,
      today: today,
    );
    if (projected > income) {
      insights.add(Insight(
        level: InsightLevel.warning,
        title: 'Bu hızla gelirini aşabilirsin',
        message: 'Şu anki harcama hızınla ay sonunda yaklaşık '
            '${formatMoneyShort(projected)} harcamış olacaksın.',
        icon: Icons.speed_rounded,
      ));
    }
  }

  for (final entry in kCategoryLimits.entries) {
    final spent = expenseByCategory[entry.key] ?? 0;
    final share = spent / income;
    final (warnAt, dangerAt) = entry.value;
    if (share < warnAt) continue;

    final isDanger = share >= dangerAt;
    final label = entry.key.label;
    insights.add(Insight(
      level: isDanger ? InsightLevel.danger : InsightLevel.warning,
      title: entry.key == Category.alisveris
          ? (isDanger ? 'Çok fazla alışveriş yaptın' : 'Alışverişe dikkat')
          : '$label harcamaların yüksek',
      message: 'Bu ay ${label.toLowerCase()} için gelirinin '
          '${percentOfAcc((share * 100).round())} (${formatMoneyShort(spent)}) '
          'harcadın. Önerilen sınır %${(warnAt * 100).round()}.',
      icon: entry.key.icon,
    ));
  }

  if (insights.isEmpty && expense > 0 && ratio < 0.5) {
    insights.add(Insight(
      level: InsightLevel.good,
      title: 'Harika gidiyorsun',
      message: 'Gelirinin sadece ${percentOfAcc(percent)} harcadın. '
          'Kalanı birikime ayırmayı düşünebilirsin.',
      icon: Icons.emoji_events_rounded,
    ));
  }

  return insights;
}
