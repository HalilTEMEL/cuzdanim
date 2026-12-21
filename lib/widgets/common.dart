import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../format.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import 'txn_sheet.dart';

/// Sayfa başlığı + altında ay seçici. Dar ekranda da taşmaz.
class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    this.overline,
    this.trailing,
    this.showMonth = true,
  });

  final String title;
  final String? overline;
  final Widget? trailing;
  final bool showMonth;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (overline != null)
                    Text(overline!,
                        style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500)),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.9,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
            ),
            ?trailing,
          ],
        ),
        if (showMonth) ...[
          const SizedBox(height: 14),
          const MonthSwitcher(),
        ],
      ],
    );
  }
}

/// ‹ Aralık 2026 › ay seçici. Başka bir aydayken "Bu ay" kısayolu çıkar.
class MonthSwitcher extends StatelessWidget {
  const MonthSwitcher({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    Widget arrow(IconData icon, String tip, VoidCallback onTap) => IconButton(
          tooltip: tip,
          visualDensity: VisualDensity.compact,
          onPressed: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          icon: Icon(icon, size: 22),
        );

    return Row(
      children: [
        Flexible(
          child: Container(
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                arrow(Icons.chevron_left_rounded, 'Önceki ay', store.previousMonth),
                Flexible(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: Text(
                      formatMonth(store.month),
                      key: ValueKey(store.month),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                arrow(Icons.chevron_right_rounded, 'Sonraki ay', store.nextMonth),
              ],
            ),
          ),
        ),
        if (!store.isCurrentMonth) ...[
          const SizedBox(width: 8),
          TextButton.icon(
            onPressed: store.goToCurrentMonth,
            icon: const Icon(Icons.today_rounded, size: 18),
            label: const Text('Bu ay'),
          ),
        ],
      ],
    );
  }
}

/// Kategori ikonu: renkli yumuşak kare içinde.
class CategoryBadge extends StatelessWidget {
  const CategoryBadge(this.category, {super.key, this.size = 44});

  final Category category;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: category.color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(size * 0.34),
      ),
      child: Icon(category.icon, color: category.color, size: size * 0.5),
    );
  }
}

/// Hedef değere sayarak ilerleyen para metni.
class AnimatedMoney extends StatelessWidget {
  const AnimatedMoney(
    this.value, {
    super.key,
    required this.style,
    this.short = false,
  });

  final double value;
  final TextStyle style;
  final bool short;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      // İlk açılışta 0'dan sayar; sonraki değişimlerde eski değerden yeniye.
      tween: Tween(begin: 0, end: value),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => Text(
        short ? formatMoneyShort(v) : formatMoney(v),
        maxLines: 1,
        style: style,
      ),
    );
  }
}

/// Kaydı siler ve alttan "Geri al" seçeneği gösterir.
void deleteWithUndo(BuildContext context, Txn txn) {
  final store = StoreScope.read(context);
  final messenger = ScaffoldMessenger.of(context);
  final removed = store.remove(txn.id);
  if (removed == null) return;
  HapticFeedback.mediumImpact();
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text('"${removed.title}" silindi'),
      duration: const Duration(seconds: 4),
      action: SnackBarAction(
        label: 'Geri al',
        onPressed: () => store.upsert(removed),
      ),
    ));
}

/// Listede tek bir kayıt. Dokununca düzenlenir, sola kaydırınca silinir.
class TxnTile extends StatelessWidget {
  const TxnTile(this.txn, {super.key});

  final Txn txn;

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: ValueKey('txn-${txn.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: AppColors.expense.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(Radii.md),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Sil',
                style: TextStyle(
                    color: AppColors.expense, fontWeight: FontWeight.w700)),
            SizedBox(width: 6),
            Icon(Icons.delete_outline_rounded, color: AppColors.expense),
          ],
        ),
      ),
      onDismissed: (_) => deleteWithUndo(context, txn),
      child: InkWell(
        borderRadius: BorderRadius.circular(Radii.md),
        onTap: () => showTxnSheet(context, existing: txn),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
          child: Row(
            children: [
              CategoryBadge(txn.category),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      txn.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        if (txn.recurring || txn.seriesId != null) ...[
                          const Icon(Icons.repeat_rounded,
                              size: 13,
                              color: AppColors.muted,
                              semanticLabel: 'Her ay tekrarlanır'),
                          const SizedBox(width: 4),
                        ],
                        Flexible(
                          child: Text(
                            txn.note.isEmpty
                                ? (txn.isExpense ? 'Gider' : 'Gelir')
                                : txn.category.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: AppColors.muted, fontSize: 12.5),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '${txn.isExpense ? '−' : '+'}${formatMoney(txn.amount)}',
                style: moneyStyle(
                  color: txn.isExpense ? AppColors.ink : AppColors.income,
                  weight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kayıtları günlere ayırıp "Bugün / Dün / 18 Aralık Cuma" başlıklarıyla listeler.
class TxnDayGroups extends StatelessWidget {
  const TxnDayGroups(this.items, {super.key, required this.now});

  /// Yeniden eskiye sıralı olmalı.
  final List<Txn> items;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final groups = <DateTime, List<Txn>>{};
    for (final t in items) {
      groups.putIfAbsent(DateUtils.dateOnly(t.date), () => []).add(t);
    }
    return Column(
      children: [
        for (final MapEntry(key: day, value: list) in groups.entries) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 14, 6, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    formatRelativeDay(day, now: now),
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                ),
                Text(
                  _dayTotal(list),
                  style: moneyStyle(
                      size: 12.5, color: AppColors.muted, weight: FontWeight.w600),
                ),
              ],
            ),
          ),
          for (final t in list) TxnTile(t),
        ],
      ],
    );
  }

  String _dayTotal(List<Txn> list) {
    final spent =
        list.where((t) => t.isExpense).fold(0.0, (s, t) => s + t.amount);
    return spent == 0 ? '' : '−${formatMoneyShort(spent)}';
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 20),
      child: Column(
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: const BoxDecoration(
              color: AppColors.goldSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 32, color: AppColors.gold),
          ),
          const SizedBox(height: 16),
          Text(title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.muted, height: 1.45)),
          if (action != null) ...[const SizedBox(height: 18), action!],
        ],
      ),
    );
  }
}

/// Küçük bilgi kutucuğu (ikon + etiket + değer).
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.caption,
    this.color = AppColors.primaryLight,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? caption;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(Radii.sm),
            ),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(height: 12),
          Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: moneyStyle(size: 19, weight: FontWeight.w800)),
          ),
          if (caption != null) ...[
            const SizedBox(height: 2),
            Text(caption!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppColors.faint, fontSize: 11.5)),
          ],
        ],
      ),
    );
  }
}

/// Geçen aya göre değişim: ▲ %12 (artış kırmızı, azalış yeşil).
class ChangeBadge extends StatelessWidget {
  const ChangeBadge({super.key, required this.current, required this.previous});

  final double current;
  final double previous;

  @override
  Widget build(BuildContext context) {
    if (previous <= 0) return const SizedBox.shrink();
    final pct = ((current - previous) / previous * 100).round();
    if (pct == 0) return const SizedBox.shrink();
    final up = pct > 0;
    final color = up ? AppColors.expense : AppColors.income;
    return Tooltip(
      message: 'Geçen aya göre',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(up ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                size: 12, color: color),
            Text('%${pct.abs() > 999 ? '999+' : pct.abs()}',
                style: moneyStyle(size: 11, color: color, weight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}
