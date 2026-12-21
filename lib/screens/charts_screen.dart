import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../format.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Kategori dağılımı, aylık karşılaştırma ve ay içi harcama birikimi grafikleri.
class ChartsScreen extends StatelessWidget {
  const ChartsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final s = store.current;
    return ListView(
      padding: EdgeInsets.fromLTRB(
          20, MediaQuery.paddingOf(context).top + 14, 20, 130),
      children: [
        const PageHeader(title: 'Grafikler'),
        if (s.expense > 0) ...[
          const SizedBox(height: 14),
          _StatsRow(store: store),
        ],
        const SectionTitle('Nereye harcadın?'),
        s.byCategory.isEmpty
            ? const SoftCard(
                child: EmptyState(
                  icon: Icons.donut_large_rounded,
                  title: 'Bu ay harcama yok',
                  message: 'Harcama ekledikçe dağılımı burada göreceksin.',
                ),
              )
            : const _CategoryDonut(),
        const SectionTitle('Son 6 ay: gelir ve gider'),
        const _MonthlyBars(),
        const SectionTitle('Ay içinde harcama birikimi'),
        const _CumulativeLine(),
      ],
    );
  }
}

/// Grafiklerde ortak kesikli yatay ızgara çizgisi.
FlLine _gridLine(double _) => const FlLine(
      color: AppColors.border,
      strokeWidth: 1,
      dashArray: [4, 4],
    );

/// Sol eksen etiketleri: 12 B, 48,7 B ... (en üstteki etiket gizlenir).
SideTitles _leftTitles(double interval) => SideTitles(
      showTitles: true,
      reservedSize: 46,
      interval: interval,
      getTitlesWidget: (value, meta) => SideTitleWidget(
        meta: meta,
        child: Text(
          value == meta.max ? '' : formatCompact(value),
          style: moneyStyle(size: 11, color: AppColors.muted, weight: FontWeight.w500),
        ),
      ),
    );

/// Grafik üst sınırını "yuvarlak" bir sayıya çeker (ızgara çizgileri düzgün çıksın).
double _niceMax(double value) {
  if (value <= 0) return 1000;
  final magnitude = pow(10, (log(value) / ln10).floor()).toDouble();
  for (final step in [1.0, 1.5, 2.0, 2.5, 3.0, 4.0, 5.0, 6.0, 8.0, 10.0]) {
    if (step * magnitude >= value) return step * magnitude;
  }
  return 10 * magnitude;
}

// ---------------------------------------------------------------------------
// Üstteki özet kutucukları
// ---------------------------------------------------------------------------

class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.store});

  final FinanceStore store;

  @override
  Widget build(BuildContext context) {
    final s = store.current;
    final days = store.isCurrentMonth ? store.now.day : store.daysInMonth;
    final expenses = s.items.where((t) => t.isExpense).toList();
    final biggest = expenses.reduce((a, b) => a.amount >= b.amount ? a : b);
    final prev = store.previous.expense;
    final change = prev > 0 ? ((s.expense - prev) / prev * 100).round() : null;

    return SoftCard(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      child: IntrinsicHeight(
        child: Row(
          children: [
            _MiniStat(
              label: 'Günlük\nortalama',
              value: formatMoneyShort(s.expense / days),
            ),
            const VerticalDivider(width: 1),
            _MiniStat(
              label: 'En büyük\nharcama',
              value: formatMoneyShort(biggest.amount),
              caption: biggest.title,
            ),
            const VerticalDivider(width: 1),
            _MiniStat(
              label: 'Geçen aya\ngöre',
              value: change == null ? '—' : '${change > 0 ? '+' : ''}%$change',
              valueColor: change == null
                  ? AppColors.ink
                  : (change > 0 ? AppColors.expense : AppColors.income),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({
    required this.label,
    required this.value,
    this.caption,
    this.valueColor = AppColors.ink,
  });

  final String label;
  final String value;
  final String? caption;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                maxLines: 2,
                style: const TextStyle(
                    color: AppColors.muted, fontSize: 12, height: 1.25)),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value,
                  style: moneyStyle(size: 17, weight: FontWeight.w800, color: valueColor)),
            ),
            if (caption != null)
              Text(caption!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.faint, fontSize: 11.5)),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Kategori dağılımı (halka grafik)
// ---------------------------------------------------------------------------

class _CategoryDonut extends StatefulWidget {
  const _CategoryDonut();

  @override
  State<_CategoryDonut> createState() => _CategoryDonutState();
}

class _CategoryDonutState extends State<_CategoryDonut> {
  int _touched = -1;

  void _select(int i) {
    if (i == _touched) return;
    HapticFeedback.selectionClick();
    setState(() => _touched = i);
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final data = store.current.byCategory.entries.toList();
    final prev = store.previous.byCategory;
    final total = store.current.expense;
    final active = _touched >= 0 && _touched < data.length ? data[_touched] : null;

    return SoftCard(
      child: Column(
        children: [
          SizedBox(
            height: 230,
            child: Stack(
              alignment: Alignment.center,
              children: [
                PieChart(
                  duration: const Duration(milliseconds: 350),
                  PieChartData(
                    sectionsSpace: 3,
                    centerSpaceRadius: 70,
                    startDegreeOffset: -90,
                    pieTouchData: PieTouchData(
                      touchCallback: (event, response) {
                        // Parmak kalkınca da seçili dilim korunur.
                        if (!event.isInterestedForInteractions) return;
                        _select(response?.touchedSection?.touchedSectionIndex ?? -1);
                      },
                    ),
                    sections: [
                      for (var i = 0; i < data.length; i++)
                        PieChartSectionData(
                          value: data[i].value,
                          color: _touched == -1 || i == _touched
                              ? data[i].key.color
                              : data[i].key.color.withValues(alpha: 0.35),
                          radius: i == _touched ? 36 : 28,
                          showTitle: false,
                        ),
                    ],
                  ),
                ),
                // Ortadaki etiket: seçili kategori ya da toplam
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (active != null) Icon(active.key.icon, color: active.key.color),
                    Text(
                      active?.key.label ?? 'Toplam gider',
                      style: const TextStyle(color: AppColors.muted, fontSize: 12.5),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      formatMoneyShort(active?.value ?? total),
                      style: moneyStyle(size: 21, weight: FontWeight.w800, letterSpacing: -0.6),
                    ),
                    if (active != null)
                      Text(
                        '%${(active.value / total * 100).toStringAsFixed(1).replaceAll('.', ',')}',
                        style: moneyStyle(
                            size: 13, color: active.key.color, weight: FontWeight.w800),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < data.length; i++)
            InkWell(
              borderRadius: BorderRadius.circular(Radii.sm),
              onTap: () => _select(_touched == i ? -1 : i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                decoration: BoxDecoration(
                  color: i == _touched
                      ? data[i].key.color.withValues(alpha: 0.08)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(Radii.sm),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: data[i].key.color,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        data[i].key.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: i == _touched ? FontWeight.w800 : FontWeight.w600,
                        ),
                      ),
                    ),
                    ChangeBadge(current: data[i].value, previous: prev[data[i].key] ?? 0),
                    SizedBox(
                      width: 42,
                      child: Text(
                        '%${(data[i].value / total * 100).round()}',
                        textAlign: TextAlign.right,
                        style: moneyStyle(size: 13, color: AppColors.muted, weight: FontWeight.w500),
                      ),
                    ),
                    SizedBox(
                      width: 84,
                      child: Text(
                        formatMoneyShort(data[i].value),
                        textAlign: TextAlign.right,
                        style: moneyStyle(weight: FontWeight.w800, size: 14),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Son 6 ay gelir / gider çubukları
// ---------------------------------------------------------------------------

class _MonthlyBars extends StatelessWidget {
  const _MonthlyBars();

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final months = store.lastMonths(6);
    final summaries = [for (final m in months) store.summaryOf(m)];
    final peak = summaries.fold<double>(0, (m, s) => max(m, max(s.income, s.expense)));
    final maxY = _niceMax(peak * 1.05);

    return SoftCard(
      padding: const EdgeInsets.fromLTRB(10, 20, 18, 12),
      child: Column(
        children: [
          SizedBox(
            height: 220,
            child: BarChart(
              duration: const Duration(milliseconds: 350),
              BarChartData(
                maxY: maxY,
                alignment: BarChartAlignment.spaceAround,
                borderData: FlBorderData(show: false),
                gridData: FlGridData(
                  drawVerticalLine: false,
                  horizontalInterval: maxY / 4,
                  getDrawingHorizontalLine: _gridLine,
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(),
                  rightTitles: const AxisTitles(),
                  leftTitles: AxisTitles(sideTitles: _leftTitles(maxY / 4)),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 28,
                      getTitlesWidget: (value, meta) {
                        final i = value.toInt();
                        final selected = i == months.length - 1;
                        return SideTitleWidget(
                          meta: meta,
                          child: Text(
                            formatMonthShort(months[i]),
                            style: TextStyle(
                              color: selected ? AppColors.ink : AppColors.muted,
                              fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                              fontSize: 12,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => AppColors.ink,
                    tooltipBorderRadius: BorderRadius.circular(10),
                    getTooltipItem: (group, groupIndex, rod, rodIndex) => BarTooltipItem(
                      '${formatMonth(months[groupIndex])}\n',
                      const TextStyle(color: Colors.white70, fontSize: 11),
                      children: [
                        TextSpan(
                          text: '${rodIndex == 0 ? 'Gelir' : 'Gider'} '
                              '${formatMoneyShort(rod.toY)}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                barGroups: [
                  for (var i = 0; i < months.length; i++)
                    BarChartGroupData(
                      x: i,
                      barsSpace: 4,
                      barRods: [
                        _rod(summaries[i].income, AppColors.income, maxY),
                        _rod(summaries[i].expense, AppColors.expense, maxY),
                      ],
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          const Wrap(
            alignment: WrapAlignment.center,
            spacing: 20,
            children: [
              _Legend(color: AppColors.income, label: 'Gelir'),
              _Legend(color: AppColors.expense, label: 'Gider'),
            ],
          ),
        ],
      ),
    );
  }

  BarChartRodData _rod(double y, Color color, double maxY) => BarChartRodData(
        toY: y,
        width: 11,
        color: color,
        borderRadius: BorderRadius.circular(6),
        backDrawRodData: BackgroundBarChartRodData(
          show: true,
          toY: maxY,
          color: AppColors.surfaceSoft.withValues(alpha: 0.6),
        ),
      );
}

// ---------------------------------------------------------------------------
// Ay içi kümülatif harcama + gelir çizgisi
// ---------------------------------------------------------------------------

class _CumulativeLine extends StatelessWidget {
  const _CumulativeLine();

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final values = store.cumulativeDailyExpense();
    final income = store.current.income;
    final peak = [...values, income].fold<double>(0, max);
    final maxY = _niceMax(peak * 1.08);
    final overIncome = income > 0 && values.isNotEmpty && values.last > income;
    final lineColor = overIncome ? AppColors.expense : AppColors.primaryLight;

    return SoftCard(
      padding: const EdgeInsets.fromLTRB(10, 20, 18, 12),
      child: Column(
        children: [
          SizedBox(
            height: 200,
            child: LineChart(
              duration: const Duration(milliseconds: 350),
              LineChartData(
                minX: 1,
                maxX: store.daysInMonth.toDouble(),
                minY: 0,
                maxY: maxY,
                borderData: FlBorderData(show: false),
                gridData: FlGridData(
                  drawVerticalLine: false,
                  horizontalInterval: maxY / 4,
                  getDrawingHorizontalLine: _gridLine,
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(),
                  rightTitles: const AxisTitles(),
                  leftTitles: AxisTitles(sideTitles: _leftTitles(maxY / 4)),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 26,
                      interval: 5,
                      getTitlesWidget: (value, meta) => SideTitleWidget(
                        meta: meta,
                        child: Text(
                          // Ay sonu etiketi (31) 30'un üstüne binmesin.
                          value == meta.max && value % 5 != 0 ? '' : '${value.toInt()}',
                          style: moneyStyle(
                              size: 11, color: AppColors.muted, weight: FontWeight.w500),
                        ),
                      ),
                    ),
                  ),
                ),
                extraLinesData: ExtraLinesData(
                  horizontalLines: [
                    if (income > 0)
                      HorizontalLine(
                        y: income,
                        color: AppColors.gold,
                        strokeWidth: 2,
                        dashArray: [6, 4],
                        label: HorizontalLineLabel(
                          show: true,
                          alignment: Alignment.topLeft,
                          padding: const EdgeInsets.only(left: 4, bottom: 4),
                          style: const TextStyle(
                            color: AppColors.gold,
                            fontWeight: FontWeight.w800,
                            fontSize: 11,
                          ),
                          labelResolver: (_) => 'Gelir ${formatMoneyShort(income)}',
                        ),
                      ),
                  ],
                ),
                lineTouchData: LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipColor: (_) => AppColors.ink,
                    tooltipBorderRadius: BorderRadius.circular(10),
                    getTooltipItems: (spots) => [
                      for (final s in spots)
                        LineTooltipItem(
                          '${s.x.toInt()}. gün\n',
                          const TextStyle(color: Colors.white70, fontSize: 11),
                          children: [
                            TextSpan(
                              text: formatMoneyShort(s.y),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: [
                      for (var i = 0; i < values.length; i++) FlSpot(i + 1.0, values[i]),
                    ],
                    isCurved: true,
                    curveSmoothness: 0.2,
                    preventCurveOverShooting: true,
                    color: lineColor,
                    barWidth: 3,
                    isStrokeCapRound: true,
                    // Sadece son noktayı (bugün) işaretle
                    dotData: FlDotData(
                      checkToShowDot: (spot, bar) => spot.x == values.length.toDouble(),
                      getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                        radius: 4.5,
                        color: Colors.white,
                        strokeWidth: 3,
                        strokeColor: lineColor,
                      ),
                    ),
                    belowBarData: BarAreaData(
                      show: true,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          lineColor.withValues(alpha: 0.22),
                          lineColor.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 20,
            children: [
              _Legend(color: lineColor, label: 'Toplam harcama'),
              if (income > 0) const _Legend(color: AppColors.gold, label: 'Gelir sınırı'),
            ],
          ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
      ],
    );
  }
}
