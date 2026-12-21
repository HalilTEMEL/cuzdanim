import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../format.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/txn_sheet.dart';

enum _TypeFilter { all, expense, income }

/// Seçili ayın kayıtlarını sıralanabilir, aranabilir bir tabloda gösterir.
class TableScreen extends StatefulWidget {
  const TableScreen({super.key});

  @override
  State<TableScreen> createState() => _TableScreenState();
}

class _TableScreenState extends State<TableScreen> {
  _TypeFilter _type = _TypeFilter.all;
  Category? _category;
  String _query = '';
  final _search = TextEditingController();

  /// 0: tarih, 1: kategori, 2: tutar
  int _sortColumn = 0;
  bool _ascending = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matchesType(Txn t) => switch (_type) {
        _TypeFilter.all => true,
        _TypeFilter.expense => t.isExpense,
        _TypeFilter.income => !t.isExpense,
      };

  List<Txn> _filtered(List<Txn> items) {
    final q = _query.trim().toLowerCase();
    final list = items.where((t) {
      if (!_matchesType(t)) return false;
      if (_category != null && t.category != _category) return false;
      if (q.isNotEmpty &&
          !t.note.toLowerCase().contains(q) &&
          !t.category.label.toLowerCase().contains(q)) {
        return false;
      }
      return true;
    }).toList();

    int compare(Txn a, Txn b) => switch (_sortColumn) {
          1 => a.category.label.compareTo(b.category.label),
          2 => a.amount.compareTo(b.amount),
          _ => a.date.compareTo(b.date),
        };
    list.sort((a, b) => _ascending ? compare(a, b) : compare(b, a));
    return list;
  }

  void _sort(int column, bool ascending) {
    HapticFeedback.selectionClick();
    setState(() {
      _sortColumn = column;
      _ascending = ascending;
    });
  }

  Future<void> _copy(FinanceStore store, List<Txn> rows) async {
    await Clipboard.setData(ClipboardData(text: store.toTsv(rows)));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('${rows.length} satır kopyalandı. '
            'Excel ya da Google E-Tablolar\'a yapıştırabilirsin.'),
      ));
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final s = store.current;
    final rows = _filtered(s.items);
    final total = rows.fold<double>(
        0, (sum, t) => sum + (t.isExpense ? -t.amount : t.amount));

    // Filtre çiplerinde sadece bu ay kullanılmış kategoriler
    final usedCategories = s.items
        .where(_matchesType)
        .map((t) => t.category)
        .toSet()
        .toList()
      ..sort((a, b) => a.index.compareTo(b.index));

    return ListView(
      padding: EdgeInsets.fromLTRB(
          20, MediaQuery.paddingOf(context).top + 14, 20, 130),
      children: [
        PageHeader(
          title: 'Tablo',
          trailing: IconButton.filledTonal(
            tooltip: 'Tabloyu kopyala (Excel)',
            onPressed: rows.isEmpty ? null : () => _copy(store, rows),
            style: IconButton.styleFrom(backgroundColor: AppColors.surface),
            icon: const Icon(Icons.copy_all_rounded, color: AppColors.primary),
          ),
        ),
        const SizedBox(height: 14),
        _SummaryStrip(income: s.income, expense: s.expense),
        const SizedBox(height: 14),
        TextField(
          controller: _search,
          onChanged: (v) => setState(() => _query = v),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Açıklama ya da kategori ara',
            prefixIcon: const Icon(Icons.search_rounded, color: AppColors.muted),
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Aramayı temizle',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => setState(() {
                      _search.clear();
                      _query = '';
                    }),
                  ),
          ),
        ),
        const SizedBox(height: 12),
        SegmentedButton<_TypeFilter>(
          showSelectedIcon: false,
          style: SegmentedButton.styleFrom(
            backgroundColor: AppColors.surface,
            selectedBackgroundColor: AppColors.primary,
            selectedForegroundColor: Colors.white,
            side: const BorderSide(color: AppColors.border),
            // Buton stillerinde font ailesi açıkça verilmeli; yoksa sistem fontuna düşer.
            textStyle: const TextStyle(fontFamily: kFontFamily, fontWeight: FontWeight.w700),
          ),
          segments: const [
            ButtonSegment(value: _TypeFilter.all, label: Text('Tümü')),
            ButtonSegment(value: _TypeFilter.expense, label: Text('Giderler')),
            ButtonSegment(value: _TypeFilter.income, label: Text('Gelirler')),
          ],
          selected: {_type},
          onSelectionChanged: (sel) => setState(() {
            _type = sel.first;
            _category = null;
          }),
        ),
        if (usedCategories.length > 1) ...[
          const SizedBox(height: 12),
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _FilterChip(
                  label: 'Hepsi',
                  color: AppColors.primary,
                  selected: _category == null,
                  onTap: () => setState(() => _category = null),
                ),
                for (final c in usedCategories)
                  _FilterChip(
                    label: c.label,
                    color: c.color,
                    selected: _category == c,
                    onTap: () => setState(() => _category = c),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        SoftCard(
          padding: EdgeInsets.zero,
          child: rows.isEmpty
              ? EmptyState(
                  icon: Icons.table_rows_outlined,
                  title: s.items.isEmpty ? 'Bu ay kayıt yok' : 'Sonuç bulunamadı',
                  message: s.items.isEmpty
                      ? 'Alttaki + butonuyla bu aya kayıt ekleyebilirsin.'
                      : 'Farklı bir arama ya da filtre dene.',
                )
              : ClipRRect(
                  borderRadius: BorderRadius.circular(Radii.lg),
                  child: LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minWidth: constraints.maxWidth),
                        child: _buildTable(rows, total),
                      ),
                    ),
                  ),
                ),
        ),
        if (rows.isNotEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: Text(
              'Sütun başlığına dokunarak sırala, satıra dokunarak düzenle.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.faint, fontSize: 12),
            ),
          ),
      ],
    );
  }

  Widget _buildTable(List<Txn> rows, double total) {
    const headerStyle = TextStyle(
      fontWeight: FontWeight.w800,
      color: AppColors.muted,
      fontSize: 12.5,
    );
    return DataTable(
      sortColumnIndex: _sortColumn,
      sortAscending: _ascending,
      showCheckboxColumn: false,
      headingRowColor: const WidgetStatePropertyAll(AppColors.surfaceSoft),
      headingRowHeight: 46,
      dataRowMinHeight: 56,
      dataRowMaxHeight: 60,
      horizontalMargin: 16,
      columnSpacing: 18,
      dividerThickness: 0.6,
      columns: [
        DataColumn(label: const Text('Tarih', style: headerStyle), onSort: _sort),
        DataColumn(label: const Text('Kategori', style: headerStyle), onSort: _sort),
        DataColumn(
          label: const Text('Tutar', style: headerStyle),
          numeric: true,
          onSort: _sort,
        ),
      ],
      rows: [
        for (final t in rows)
          DataRow(
            onSelectChanged: (_) => showTxnSheet(context, existing: t),
            cells: [
              DataCell(Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(formatDayMonth(t.date),
                      style: moneyStyle(size: 13.5, weight: FontWeight.w600)),
                  Text(formatWeekday(t.date),
                      style: const TextStyle(fontSize: 11.5, color: AppColors.muted)),
                ],
              )),
              DataCell(Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: t.category.color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 130),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(t.category.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                        if (t.note.isNotEmpty)
                          Text(
                            t.note,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: AppColors.muted, fontSize: 12),
                          ),
                      ],
                    ),
                  ),
                ],
              )),
              DataCell(Text(
                '${t.isExpense ? '−' : '+'}${formatMoney(t.amount)}',
                style: moneyStyle(
                  weight: FontWeight.w800,
                  size: 14,
                  color: t.isExpense ? AppColors.expense : AppColors.income,
                ),
              )),
            ],
          ),
        // Alt toplam satırı
        DataRow(
          color: const WidgetStatePropertyAll(AppColors.goldSoft),
          cells: [
            DataCell(Text(
              _type == _TypeFilter.all ? 'Net' : 'Toplam',
              style: const TextStyle(fontWeight: FontWeight.w800),
            )),
            DataCell(Text('${rows.length} kayıt',
                style: const TextStyle(color: AppColors.muted, fontSize: 12.5))),
            DataCell(Text(
              '${total < 0 ? '−' : '+'}${formatMoney(total.abs())}',
              style: moneyStyle(
                weight: FontWeight.w800,
                size: 14,
                color: total < 0 ? AppColors.expense : AppColors.income,
              ),
            )),
          ],
        ),
      ],
    );
  }
}

/// Gelir · Gider · Net üçlü özet.
class _SummaryStrip extends StatelessWidget {
  const _SummaryStrip({required this.income, required this.expense});

  final double income;
  final double expense;

  @override
  Widget build(BuildContext context) {
    Widget cell(String label, double value, Color color) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: const TextStyle(color: AppColors.muted, fontSize: 12)),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(formatMoneyShort(value),
                    style: moneyStyle(size: 16, weight: FontWeight.w800, color: color)),
              ),
            ],
          ),
        );

    final net = income - expense;
    return SoftCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Row(
        children: [
          cell('Gelir', income, AppColors.income),
          cell('Gider', expense, AppColors.expense),
          cell('Net', net, net < 0 ? AppColors.expense : AppColors.ink),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: selected ? color : AppColors.surface,
        shape: StadiumBorder(
          side: BorderSide(color: selected ? color : AppColors.border),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Center(
              child: Text(
                label,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: selected ? Colors.white : AppColors.ink,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
