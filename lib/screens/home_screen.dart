import 'package:flutter/material.dart';

import '../format.dart';
import '../insights.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/txn_sheet.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onSeeAll});

  /// "Tümünü gör" ile tablo sekmesine geçer.
  final VoidCallback onSeeAll;

  static String _greeting(DateTime now) {
    final h = now.hour;
    if (h < 6) return 'İyi geceler';
    if (h < 12) return 'Günaydın';
    if (h < 18) return 'İyi günler';
    return 'İyi akşamlar';
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final now = store.now;
    final s = store.current;
    final insights = buildInsights(
      income: s.income,
      expense: s.expense,
      expenseByCategory: s.byCategory,
      today: store.isCurrentMonth ? now : null,
    );

    return ListView(
      padding: EdgeInsets.fromLTRB(
          20, MediaQuery.paddingOf(context).top + 14, 20, 130),
      children: [
        PageHeader(
          overline: '${_greeting(now)} · ${formatDayMonth(now)}',
          title: 'Cüzdanım',
        ),
        const SizedBox(height: 16),
        _BalanceCard(summary: s),
        if (store.isEmpty) ...[
          const SizedBox(height: 16),
          const _WelcomeCard(),
        ] else ...[
          if (s.items.isNotEmpty) ...[
            const SizedBox(height: 12),
            _QuickStats(store: store),
          ],
          if (insights.isNotEmpty) ...[
            const SectionTitle('Uyarılar ve öneriler'),
            for (final (i, insight) in insights.indexed) ...[
              if (i > 0) const SizedBox(height: 10),
              _InsightCard(insight),
            ],
          ],
          if (s.byCategory.isNotEmpty) ...[
            const SectionTitle('En çok harcadıkların'),
            SoftCard(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Column(
                children: [
                  for (final e in s.byCategory.entries.take(4))
                    _CategoryBar(
                      category: e.key,
                      amount: e.value,
                      share: e.value / s.expense,
                      previous: store.previous.byCategory[e.key] ?? 0,
                    ),
                ],
              ),
            ),
          ],
          SectionTitle(
            'Son işlemler',
            trailing: s.items.length > 6
                ? TextButton(onPressed: onSeeAll, child: const Text('Tümünü gör'))
                : null,
          ),
          SoftCard(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
            child: s.items.isEmpty
                ? const EmptyState(
                    icon: Icons.receipt_long_outlined,
                    title: 'Bu ay kayıt yok',
                    message: 'Alttaki + butonuyla bu aya gelir ya da gider ekleyebilirsin.',
                  )
                : TxnDayGroups(s.items.take(6).toList(), now: now),
          ),
          if (s.items.isNotEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 10),
              child: Text(
                'Düzenlemek için dokun, silmek için sola kaydır.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.faint, fontSize: 12),
              ),
            ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({required this.summary});

  final MonthSummary summary;

  @override
  Widget build(BuildContext context) {
    final income = summary.income;
    final expense = summary.expense;
    final balance = summary.balance;
    final ratio = income == 0 ? 0.0 : expense / income;
    final barColor = ratio >= 0.8
        ? const Color(0xFFFF9B8C)
        : (ratio >= 0.6 ? const Color(0xFFE9C77D) : const Color(0xFF93E2B8));

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: AppColors.heroGradient,
        borderRadius: BorderRadius.circular(Radii.xl),
        boxShadow: const [
          BoxShadow(
            color: Color(0x381D4A39),
            blurRadius: 30,
            offset: Offset(0, 14),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Dekoratif altın halkalar
          Positioned(
            right: -60,
            top: -70,
            child: _Ring(size: 200, alpha: 0.10, filled: true),
          ),
          Positioned(right: 24, top: 22, child: _Ring(size: 44, alpha: 0.45)),
          Positioned(right: -30, bottom: -50, child: _Ring(size: 120, alpha: 0.12)),
          Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Bu ay kalan',
                    style: TextStyle(
                        color: Colors.white70,
                        fontSize: 14,
                        fontWeight: FontWeight.w500)),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: AnimatedMoney(
                    balance,
                    style: moneyStyle(
                      size: 36,
                      weight: FontWeight.w800,
                      letterSpacing: -1.2,
                      color: balance < 0 ? const Color(0xFFFFB9AE) : Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: _HeroStat(
                        label: 'Gelir',
                        value: income,
                        icon: Icons.north_east_rounded,
                        color: const Color(0xFF93E2B8),
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 34,
                      margin: const EdgeInsets.symmetric(horizontal: 12),
                      color: Colors.white24,
                    ),
                    Expanded(
                      child: _HeroStat(
                        label: 'Gider',
                        value: expense,
                        icon: Icons.south_west_rounded,
                        color: const Color(0xFFFFB9AE),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                if (income > 0) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: ratio.clamp(0.0, 1.0)),
                      duration: const Duration(milliseconds: 800),
                      curve: Curves.easeOutCubic,
                      builder: (_, v, _) => LinearProgressIndicator(
                        value: v,
                        minHeight: 8,
                        backgroundColor: Colors.white.withValues(alpha: 0.14),
                        valueColor: AlwaysStoppedAnimation(barColor),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Gelirinin ${percentOf((ratio * 100).round())} harcandı',
                    style: const TextStyle(color: Colors.white70, fontSize: 12.5),
                  ),
                ] else
                  SizedBox(
                    width: double.infinity,
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        backgroundColor: AppColors.goldSoft,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(Radii.md)),
                      ),
                      onPressed: () =>
                          showTxnSheet(context, initialType: TxnType.income),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Bu ayın gelirini ekle'),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Ring extends StatelessWidget {
  const _Ring({required this.size, required this.alpha, this.filled = false});

  final double size;
  final double alpha;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.gold.withValues(alpha: alpha);
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: filled ? c : null,
          border: filled ? null : Border.all(color: c, width: 1.5),
        ),
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final double value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 16, color: color),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: const TextStyle(color: Colors.white70, fontSize: 12)),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: AnimatedMoney(
                  value,
                  short: true,
                  style: moneyStyle(
                      size: 16, color: Colors.white, weight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------

/// Günlük harcama hakkı + birikim oranı kutucukları.
class _QuickStats extends StatelessWidget {
  const _QuickStats({required this.store});

  final FinanceStore store;

  @override
  Widget build(BuildContext context) {
    final s = store.current;
    final allowance = store.dailyAllowance;
    final daysElapsed = store.isCurrentMonth ? store.now.day : store.daysInMonth;

    final first = allowance != null
        ? StatTile(
            icon: Icons.calendar_month_rounded,
            label: 'Günlük bütçen',
            value: formatMoneyShort(allowance),
            caption: '${store.daysLeft} gün kaldı',
            color: AppColors.primaryLight,
          )
        : StatTile(
            icon: Icons.insights_rounded,
            label: 'Günlük ortalama gider',
            value: formatMoneyShort(s.expense / daysElapsed),
            caption: '$daysElapsed güne göre',
            color: AppColors.primaryLight,
          );

    final second = s.income > 0
        ? StatTile(
            icon: Icons.savings_rounded,
            label: 'Birikim oranı',
            value: '%${(s.balance / s.income * 100).round().clamp(0, 100)}',
            caption: 'gelirinden kalan',
            color: AppColors.gold,
          )
        : StatTile(
            icon: Icons.receipt_long_rounded,
            label: 'İşlem sayısı',
            value: '${s.items.length}',
            caption: 'bu ay',
            color: AppColors.gold,
          );

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: first),
          const SizedBox(width: 12),
          Expanded(child: second),
        ],
      ),
    );
  }
}

class _InsightCard extends StatelessWidget {
  const _InsightCard(this.insight);

  final Insight insight;

  @override
  Widget build(BuildContext context) {
    final color = switch (insight.level) {
      InsightLevel.danger => AppColors.expense,
      InsightLevel.warning => AppColors.warning,
      InsightLevel.good => AppColors.income,
    };
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Color.alphaBlend(color.withValues(alpha: 0.07), AppColors.surface),
        borderRadius: BorderRadius.circular(Radii.lg),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(Radii.sm),
            ),
            child: Icon(insight.icon, color: color, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(insight.title,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: Color.lerp(color, Colors.black, 0.3),
                    )),
                const SizedBox(height: 4),
                Text(insight.message,
                    style: const TextStyle(
                        color: AppColors.ink, fontSize: 13.5, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryBar extends StatelessWidget {
  const _CategoryBar({
    required this.category,
    required this.amount,
    required this.share,
    required this.previous,
  });

  final Category category;
  final double amount;
  final double share;
  final double previous;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          CategoryBadge(category, size: 42),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(category.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    ChangeBadge(current: amount, previous: previous),
                    const SizedBox(width: 8),
                    Text(formatMoneyShort(amount),
                        style: moneyStyle(weight: FontWeight.w800)),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: share),
                    duration: const Duration(milliseconds: 700),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, _) => LinearProgressIndicator(
                      value: v,
                      minHeight: 6,
                      backgroundColor: AppColors.surfaceSoft,
                      valueColor: AlwaysStoppedAnimation(category.color),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WelcomeCard extends StatelessWidget {
  const _WelcomeCard();

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    Widget step(int n, String title, String text) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: AppColors.goldSoft,
                  shape: BoxShape.circle,
                ),
                child: Text('$n',
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, color: AppColors.gold)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(text,
                        style: const TextStyle(
                            color: AppColors.muted, fontSize: 13, height: 1.35)),
                  ],
                ),
              ),
            ],
          ),
        );

    return SoftCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Icon(Icons.waving_hand_rounded, color: AppColors.gold, size: 22),
              SizedBox(width: 8),
              Text('Hoş geldin',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 4),
          const Text('Üç adımda bütçeni kontrol altına al.',
              style: TextStyle(color: AppColors.muted)),
          const SizedBox(height: 12),
          step(1, 'Gelirini ekle', 'Maaşını ya da aylık gelirini gir.'),
          step(2, 'Harcamalarını kaydet', 'Alttaki + ile saniyeler içinde ekle.'),
          step(3, 'Takip et', 'Tablo ve grafiklerle nereye harcadığını gör.'),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: () => showTxnSheet(context, initialType: TxnType.income),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Gelirimi ekle'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: store.loadSampleData,
            icon: const Icon(Icons.auto_awesome_rounded, size: 18),
            label: const Text('Örnek verilerle keşfet'),
          ),
        ],
      ),
    );
  }
}
