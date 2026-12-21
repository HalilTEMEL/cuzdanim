import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../amount_input.dart';
import '../format.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import 'common.dart';

/// Yeni kayıt eklemek ya da [existing] kaydı düzenlemek için alt panel.
Future<void> showTxnSheet(
  BuildContext context, {
  Txn? existing,
  TxnType initialType = TxnType.expense,
}) {
  final store = StoreScope.read(context);
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.xl)),
    ),
    builder: (_) => _TxnSheet(
      store: store,
      existing: existing,
      initialType: initialType,
    ),
  );
}

class _TxnSheet extends StatefulWidget {
  const _TxnSheet({
    required this.store,
    required this.existing,
    required this.initialType,
  });

  final FinanceStore store;
  final Txn? existing;
  final TxnType initialType;

  @override
  State<_TxnSheet> createState() => _TxnSheetState();
}

class _TxnSheetState extends State<_TxnSheet> {
  late TxnType _type;
  late Category _category;
  late DateTime _date;
  late AmountInput _amount;
  late final TextEditingController _note;
  final _noteFocus = FocusNode();
  bool _showError = false;
  late bool _recurring;

  bool get _isEdit => widget.existing != null;
  Color get _accent => _type == TxnType.expense ? AppColors.expense : AppColors.income;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _type = e?.type ?? widget.initialType;
    _category = e?.category ?? Category.forType(_type).first;
    _date = e?.date ?? _defaultDate();
    _amount = e == null ? const AmountInput() : AmountInput.fromValue(e.amount);
    _note = TextEditingController(text: e?.note ?? '');
    _recurring = e?.recurring ?? false;
    // Açıklama alanı odaklanınca tuş takımını gizlemek için yeniden çiz.
    _noteFocus.addListener(() => setState(() {}));
  }

  /// Bu ay seçiliyse bugün; geçmiş ayda ayın son günü; gelecekte ilk günü.
  DateTime _defaultDate() {
    final now = widget.store.now;
    final m = widget.store.month;
    if (widget.store.isCurrentMonth) return now;
    if (m.isBefore(now)) {
      return DateTime(m.year, m.month, DateUtils.getDaysInMonth(m.year, m.month), 12);
    }
    return DateTime(m.year, m.month, 1, 12);
  }

  @override
  void dispose() {
    _note.dispose();
    _noteFocus.dispose();
    super.dispose();
  }

  void _setType(TxnType type) {
    if (type == _type) return;
    HapticFeedback.selectionClick();
    setState(() {
      _type = type;
      _category = Category.forType(type).first;
    });
  }

  void _key(String k) {
    HapticFeedback.selectionClick();
    setState(() {
      _amount = k == '⌫' ? _amount.backspace() : _amount.press(k);
      _showError = false;
    });
  }

  Future<void> _pickDate() async {
    _noteFocus.unfocus();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2015),
      lastDate: DateTime(2100),
      helpText: 'Tarih seç',
    );
    if (picked != null) {
      setState(() => _date = DateTime(picked.year, picked.month, picked.day, 12));
    }
  }

  void _save() {
    if (_amount.value <= 0) {
      HapticFeedback.heavyImpact();
      setState(() => _showError = true);
      return;
    }
    HapticFeedback.lightImpact();
    widget.store.upsert(Txn(
      id: widget.existing?.id ?? widget.store.newId(),
      amount: _amount.value,
      category: _category,
      date: _date,
      note: _note.text.trim(),
      recurring: _recurring,
      seriesId: widget.existing?.seriesId,
    ));
    Navigator.pop(context);
  }

  void _delete() {
    deleteWithUndo(context, widget.existing!);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final keyboardOpen = _noteFocus.hasFocus;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Başlık yerine doğrudan Gider/Gelir seçimi (ekran alanından tasarruf).
            Semantics(
              header: true,
              label: _isEdit ? 'Kaydı düzenle' : 'Yeni kayıt',
              child: Row(
                children: [
                  Expanded(child: _TypeSwitch(type: _type, onChanged: _setType)),
                  if (_isEdit) ...[
                    const SizedBox(width: 8),
                    IconButton.filledTonal(
                      tooltip: 'Kaydı sil',
                      onPressed: _delete,
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.expense.withValues(alpha: 0.1),
                        minimumSize: const Size(52, 52),
                      ),
                      icon: const Icon(Icons.delete_outline_rounded,
                          color: AppColors.expense),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            _AmountDisplay(
              amount: _amount,
              color: _accent,
              error: _showError,
            ),
            const SizedBox(height: 10),
            _CategoryStrip(
              type: _type,
              selected: _category,
              onSelect: (c) {
                HapticFeedback.selectionClick();
                setState(() => _category = c);
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _note,
              focusNode: _noteFocus,
              maxLength: 60,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                hintText: 'Açıklama ekle (isteğe bağlı)',
                prefixIcon: Icon(Icons.edit_note_rounded, color: AppColors.muted),
                counterText: '',
              ),
            ),
            const SizedBox(height: 10),
            _DateChips(
              date: _date,
              now: widget.store.now,
              onChanged: (d) => setState(() => _date = d),
              onPick: _pickDate,
              recurring: _recurring,
              onRecurringChanged: (v) {
                HapticFeedback.selectionClick();
                setState(() => _recurring = v);
              },
            ),
            // Tekrar açıkken ne olacağını kısaca anlat.
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              child: _recurring
                  ? Padding(
                      padding: const EdgeInsets.only(top: 6, left: 4),
                      child: Text(
                        _type == TxnType.income
                            ? 'Bu gelir sonraki aylara otomatik eklenecek.'
                            : 'Bu gider sonraki aylara otomatik eklenecek.',
                        style: const TextStyle(color: AppColors.muted, fontSize: 12),
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
            // Açıklama yazılırken telefon klavyesi açılır, tuş takımı gizlenir.
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              child: keyboardOpen
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: _Keypad(onKey: _key),
                    ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _save,
              style: FilledButton.styleFrom(backgroundColor: _accent),
              child: Text(_isEdit
                  ? 'Değişiklikleri kaydet'
                  : (_type == TxnType.expense ? 'Harcamayı ekle' : 'Geliri ekle')),
            ),
          ],
        ),
      ),
    );
  }
}

class _AmountDisplay extends StatelessWidget {
  const _AmountDisplay({
    required this.amount,
    required this.color,
    required this.error,
  });

  final AmountInput amount;
  final Color color;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final c = amount.isEmpty ? AppColors.faint : color;
    return Column(
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text.rich(
            TextSpan(children: [
              TextSpan(
                text: '₺',
                style: moneyStyle(size: 28, color: c, weight: FontWeight.w700),
              ),
              TextSpan(
                text: amount.display,
                style: moneyStyle(
                    size: 44, color: c, weight: FontWeight.w800, letterSpacing: -1.5),
              ),
            ]),
          ),
        ),
        AnimatedOpacity(
          duration: const Duration(milliseconds: 150),
          opacity: error ? 1 : 0,
          child: const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Text('Lütfen bir tutar gir',
                style: TextStyle(
                    color: AppColors.expense,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600)),
          ),
        ),
      ],
    );
  }
}

class _TypeSwitch extends StatelessWidget {
  const _TypeSwitch({required this.type, required this.onChanged});

  final TxnType type;
  final ValueChanged<TxnType> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget option(TxnType t, String label, IconData icon, Color color) {
      final selected = t == type;
      return Expanded(
        child: Semantics(
          selected: selected,
          button: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onChanged(t),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              height: 44,
              decoration: BoxDecoration(
                color: selected ? AppColors.surface : Colors.transparent,
                borderRadius: BorderRadius.circular(Radii.sm),
                boxShadow: selected
                    ? const [BoxShadow(color: Color(0x12000000), blurRadius: 10)]
                    : null,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 18, color: selected ? color : AppColors.muted),
                  const SizedBox(width: 6),
                  Text(label,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: selected ? color : AppColors.muted,
                      )),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surfaceSoft,
        borderRadius: BorderRadius.circular(Radii.md),
      ),
      child: Row(
        children: [
          option(TxnType.expense, 'Gider', Icons.south_west_rounded, AppColors.expense),
          option(TxnType.income, 'Gelir', Icons.north_east_rounded, AppColors.income),
        ],
      ),
    );
  }
}

/// Yatay kaydırılan kategori seçici.
class _CategoryStrip extends StatelessWidget {
  const _CategoryStrip({
    required this.type,
    required this.selected,
    required this.onSelect,
  });

  final TxnType type;
  final Category selected;
  final ValueChanged<Category> onSelect;

  @override
  Widget build(BuildContext context) {
    final cats = Category.forType(type);
    return SizedBox(
      height: 84,
      child: ListView.separated(
        key: PageStorageKey(type),
        scrollDirection: Axis.horizontal,
        itemCount: cats.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (_, i) {
          final c = cats[i];
          final isSel = c == selected;
          return Semantics(
            button: true,
            selected: isSel,
            label: c.label,
            excludeSemantics: true, // etiket iki kez okunmasın
            child: InkWell(
              borderRadius: BorderRadius.circular(Radii.md),
              onTap: () => onSelect(c),
              child: SizedBox(
                width: 70,
                child: Column(
                  children: [
                    const SizedBox(height: 4),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        color: isSel ? c.color : c.color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(17),
                        boxShadow: isSel
                            ? [
                                BoxShadow(
                                  color: c.color.withValues(alpha: 0.35),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                )
                              ]
                            : null,
                      ),
                      child: Icon(c.icon,
                          color: isSel ? Colors.white : c.color, size: 24),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      c.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: isSel ? FontWeight.w800 : FontWeight.w500,
                        color: isSel ? AppColors.ink : AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Tarih kısayolları (Bugün / Dün / takvim) ve "Her ay" tekrar çipi.
class _DateChips extends StatelessWidget {
  const _DateChips({
    required this.date,
    required this.now,
    required this.onChanged,
    required this.onPick,
    required this.recurring,
    required this.onRecurringChanged,
  });

  final DateTime date;
  final DateTime now;
  final ValueChanged<DateTime> onChanged;
  final VoidCallback onPick;
  final bool recurring;
  final ValueChanged<bool> onRecurringChanged;

  @override
  Widget build(BuildContext context) {
    final today = DateUtils.dateOnly(now);
    final yesterday = today.subtract(const Duration(days: 1));
    final d = DateUtils.dateOnly(date);
    final isToday = d == today;
    final isYesterday = d == yesterday;
    final isOther = !isToday && !isYesterday;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _Chip(
          label: 'Bugün',
          selected: isToday,
          onTap: () => onChanged(now),
        ),
        _Chip(
          label: 'Dün',
          selected: isYesterday,
          onTap: () => onChanged(yesterday.add(const Duration(hours: 12))),
        ),
        _Chip(
          label: isOther ? formatDate(date) : 'Tarih',
          icon: Icons.calendar_today_rounded,
          selected: isOther,
          onTap: onPick,
        ),
        _Chip(
          label: 'Her ay',
          icon: Icons.repeat_rounded,
          selected: recurring,
          tooltip: 'Her ay tekrarla',
          accent: AppColors.gold,
          onTap: () => onRecurringChanged(!recurring),
        ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.tooltip,
    this.accent = AppColors.primary,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final String? tooltip;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : AppColors.ink;
    final chip = Material(
      color: selected ? accent : AppColors.surface,
      shape: StadiumBorder(
        side: BorderSide(color: selected ? accent : AppColors.border),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 15, color: fg),
                const SizedBox(width: 6),
              ],
              Text(label,
                  style: TextStyle(
                      color: fg, fontWeight: FontWeight.w600, fontSize: 13.5)),
            ],
          ),
        ),
      ),
    );
    return Semantics(
      selected: selected,
      button: true,
      child: tooltip == null ? chip : Tooltip(message: tooltip!, child: chip),
    );
  }
}

/// 3x4 sayısal tuş takımı. Tuş yüksekliği sabittir (telefonda da tablette de
/// aynı his); genişlik ekrana yayılır.
class _Keypad extends StatelessWidget {
  const _Keypad({required this.onKey});

  final ValueChanged<String> onKey;

  static const _rows = [
    ['1', '2', '3'],
    ['4', '5', '6'],
    ['7', '8', '9'],
    [',', '0', '⌫'],
  ];
  static const _keyHeight = 50.0;
  static const _gap = 8.0;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final (i, row) in _rows.indexed) ...[
          if (i > 0) const SizedBox(height: _gap),
          Row(
            children: [
              for (final (j, k) in row.indexed) ...[
                if (j > 0) const SizedBox(width: _gap),
                Expanded(child: _key(k)),
              ],
            ],
          ),
        ],
      ],
    );
  }

  Widget _key(String k) {
    final isAux = k == '⌫' || k == ',';
    return Material(
      color: isAux ? AppColors.surfaceSoft : AppColors.surface,
      borderRadius: BorderRadius.circular(Radii.md),
      child: InkWell(
        borderRadius: BorderRadius.circular(Radii.md),
        onTap: () => onKey(k),
        child: SizedBox(
          height: _keyHeight,
          child: Center(
            child: k == '⌫'
                ? const Icon(Icons.backspace_outlined, size: 22, semanticLabel: 'Sil')
                : Text(k, style: moneyStyle(size: 24, weight: FontWeight.w600)),
          ),
        ),
      ),
    );
  }
}
