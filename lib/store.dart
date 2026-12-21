import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'format.dart';
import 'models.dart';

/// Bir ayın özet rakamları (bir kez hesaplanır, kayıt değişince yenilenir).
class MonthSummary {
  MonthSummary(this.items)
      : income = items.where((t) => !t.isExpense).fold(0.0, (s, t) => s + t.amount),
        expense = items.where((t) => t.isExpense).fold(0.0, (s, t) => s + t.amount),
        byCategory = _byCategory(items);

  /// Yeniden eskiye sıralı.
  final List<Txn> items;
  final double income;
  final double expense;

  /// Büyükten küçüğe sıralı gider kategorileri.
  final Map<Category, double> byCategory;

  double get balance => income - expense;

  static Map<Category, double> _byCategory(List<Txn> items) {
    final map = <Category, double>{};
    for (final t in items.where((t) => t.isExpense)) {
      map[t.category] = (map[t.category] ?? 0) + t.amount;
    }
    return Map.fromEntries(
      map.entries.toList()..sort((a, b) => b.value.compareTo(a.value)),
    );
  }
}

/// Tüm kayıtları tutan, cihazda saklayan ve özetleri hesaplayan sınıf.
class FinanceStore extends ChangeNotifier {
  FinanceStore({DateTime Function()? clock}) : _clock = clock ?? DateTime.now {
    final now = _clock();
    _month = DateTime(now.year, now.month);
  }

  static const _storageKey = 'cuzdanim.transactions.v1';
  static const _skippedKey = 'cuzdanim.skipped.v1';

  /// Test edilebilirlik için "şimdi"yi veren fonksiyon.
  final DateTime Function() _clock;
  final List<Txn> _items = [];

  /// Ay özetleri önbelleği; anahtar: yıl*12+ay. Kayıt değişince temizlenir.
  final Map<int, MonthSummary> _cache = {};

  /// Kullanıcının sildiği tekrarlayan kopyalar ("seriId@2026-12").
  /// Bunlar otomatik olarak yeniden oluşturulmaz.
  final Set<String> _skipped = {};

  late DateTime _month;
  int _idCounter = 0;

  DateTime get now => _clock();
  List<Txn> get all => List.unmodifiable(_items);
  bool get isEmpty => _items.isEmpty;
  DateTime get month => _month;

  bool get isCurrentMonth => _sameMonth(_month, now);

  static bool _sameMonth(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month;

  // ---- Saklama ----

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          _items
            ..clear()
            ..addAll(decoded.map(Txn.tryParse).whereType<Txn>());
        }
      }
      _skipped
        ..clear()
        ..addAll(prefs.getStringList(_skippedKey) ?? const []);
    } catch (e) {
      // Bozuk veri uygulamayı açılışta çökertmesin; boş başlarız.
      debugPrint('Kayıtlar okunamadı: $e');
    }
    if (_applyRecurring()) {
      _changed();
    } else {
      _cache.clear();
      notifyListeners();
    }
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _storageKey,
        jsonEncode(_items.map((t) => t.toJson()).toList()),
      );
      await prefs.setStringList(_skippedKey, _skipped.toList());
    } catch (e) {
      debugPrint('Kayıtlar yazılamadı: $e');
    }
  }

  /// Her değişiklikten sonra: önbelleği temizle, ekranları yenile, diske yaz.
  /// Yazma arka planda yapılır; arayüz beklemez.
  void _changed() {
    _cache.clear();
    notifyListeners();
    unawaited(_save());
  }

  /// Uygulama ön plana geldiğinde çağrılır: ay değiştiyse tekrarlayan
  /// kayıtları yeni aya ekler.
  void refresh() {
    if (_applyRecurring()) {
      _changed();
    } else {
      notifyListeners();
    }
  }

  // ---- Tekrarlayan kayıtlar ----

  static String _monthKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}';

  static String _skipKey(Txn t) => '${t.seriesId}@${_monthKey(t.date)}';

  /// Her tekrarlayan seri için, son kopyadan bu aya kadar eksik ayları doldurur.
  /// Bir şey eklendiyse true döner.
  bool _applyRecurring() {
    final current = DateTime(now.year, now.month);
    final series = <String, List<Txn>>{};
    for (final t in _items) {
      if (t.seriesId != null) series.putIfAbsent(t.seriesId!, () => []).add(t);
    }

    var added = false;
    for (final list in series.values) {
      list.sort((a, b) => a.date.compareTo(b.date));
      final latest = list.last;
      if (!latest.recurring) continue; // seri durdurulmuş

      // Gün olarak serinin ilk kaydı esas alınır (31 → Şubat'ta 28 → Mart'ta yine 31).
      final anchorDay = list.first.date.day;
      var m = DateTime(latest.date.year, latest.date.month + 1);
      while (!m.isAfter(current)) {
        final key = '${latest.seriesId}@${_monthKey(m)}';
        final exists = list.any((t) => _sameMonth(t.date, m));
        if (!exists && !_skipped.contains(key)) {
          final day = min(anchorDay, DateUtils.getDaysInMonth(m.year, m.month));
          _items.add(latest.copyWith(
            id: newId(),
            date: DateTime(m.year, m.month, day, latest.date.hour, latest.date.minute),
          ));
          added = true;
        }
        m = DateTime(m.year, m.month + 1);
      }
    }
    return added;
  }

  /// Bir serideki tekrarı bu kayıttan itibaren durdurur.
  void _stopSeries(String seriesId, DateTime from) {
    for (var i = 0; i < _items.length; i++) {
      final t = _items[i];
      if (t.seriesId == seriesId && !t.date.isBefore(DateUtils.dateOnly(from))) {
        _items[i] = t.copyWith(recurring: false);
      }
    }
  }

  // ---- Ay seçimi ----

  void previousMonth() => _setMonth(DateTime(_month.year, _month.month - 1));
  void nextMonth() => _setMonth(DateTime(_month.year, _month.month + 1));
  void goToCurrentMonth() => _setMonth(DateTime(now.year, now.month));

  void _setMonth(DateTime m) {
    if (m == _month) return;
    _month = m;
    notifyListeners();
  }

  // ---- Kayıt işlemleri ----

  String newId() => '${now.microsecondsSinceEpoch}-${_idCounter++}';

  /// Yeni kaydı ekler ya da aynı id'li kaydı günceller.
  ///
  /// Tekrarlama açıldıysa kayda bir seri kimliği verilir ve geçmiş tarihli
  /// bir kayıtsa bu aya kadarki eksik aylar hemen doldurulur. Tekrarlama
  /// kapatıldıysa seri bu kayıttan itibaren durdurulur.
  void upsert(Txn txn) {
    var t = txn;
    if (t.recurring && t.seriesId == null) t = t.copyWith(seriesId: t.id);

    final i = _items.indexWhere((e) => e.id == t.id);
    final wasRecurring = i != -1 && _items[i].recurring;
    if (i == -1) {
      _items.add(t);
    } else {
      _items[i] = t;
    }
    if (wasRecurring && !t.recurring && t.seriesId != null) {
      _stopSeries(t.seriesId!, t.date);
    }
    // Geri alınan bir silme ise "atlandı" işaretini kaldır.
    if (t.seriesId != null) _skipped.remove(_skipKey(t));
    _applyRecurring();
    _changed();
  }

  /// Siler ve silinen kaydı döndürür (geri almak için `upsert`).
  /// Tekrarlayan bir kopya silinirse o ay "atlandı" sayılır, yeniden oluşmaz.
  Txn? remove(String id) {
    final i = _items.indexWhere((t) => t.id == id);
    if (i == -1) return null;
    final removed = _items.removeAt(i);
    if (removed.seriesId != null) _skipped.add(_skipKey(removed));
    _changed();
    return removed;
  }

  void clearAll() {
    _items.clear();
    _skipped.clear();
    _changed();
  }

  // ---- Özetler ----

  MonthSummary summaryOf(DateTime month) {
    final key = month.year * 12 + month.month;
    return _cache.putIfAbsent(key, () {
      final list = _items.where((t) => _sameMonth(t.date, month)).toList()
        ..sort((a, b) => b.date.compareTo(a.date));
      return MonthSummary(list);
    });
  }

  MonthSummary get current => summaryOf(_month);
  MonthSummary get previous =>
      summaryOf(DateTime(_month.year, _month.month - 1));

  /// Seçili ay dahil son [count] ay, eskiden yeniye.
  List<DateTime> lastMonths(int count) => List.generate(
        count,
        (i) => DateTime(_month.year, _month.month - (count - 1 - i)),
      );

  int get daysInMonth => DateUtils.getDaysInMonth(_month.year, _month.month);

  /// Bu ay için bugün dahil kalan gün sayısı (geçmiş/gelecek ayda null).
  int? get daysLeft => isCurrentMonth ? daysInMonth - now.day + 1 : null;

  /// Bu ay kalan bakiyeyi kalan günlere bölerek günlük harcama hakkı.
  double? get dailyAllowance {
    final left = daysLeft;
    final s = current;
    if (left == null || s.income <= 0 || s.balance <= 0) return null;
    return s.balance / left;
  }

  /// Ayın her günü için o güne kadarki toplam harcama.
  /// Bu ay için bugüne kadar (ileri tarihli kayıt varsa onun gününe kadar).
  List<double> cumulativeDailyExpense() {
    final perDay = List<double>.filled(daysInMonth, 0);
    var lastDay = 0;
    for (final t in current.items.where((t) => t.isExpense)) {
      perDay[t.date.day - 1] += t.amount;
      lastDay = max(lastDay, t.date.day);
    }
    var running = 0.0;
    final all = [for (final v in perDay) running += v];
    if (!isCurrentMonth) return all;
    return all.take(max(now.day, lastDay)).toList();
  }

  /// Seçili ayın kayıtlarını sekmeyle ayrılmış metin olarak verir
  /// (Excel / Google E-Tablolar'a doğrudan yapıştırılabilir).
  String toTsv(List<Txn> rows) {
    final b = StringBuffer('Tarih\tTür\tKategori\tAçıklama\tTutar\n');
    for (final t in rows) {
      final amount = (t.isExpense ? -t.amount : t.amount)
          .toStringAsFixed(2)
          .replaceAll('.', ',');
      final note = t.note.replaceAll(RegExp(r'[\t\n\r]'), ' ');
      b.writeln('${formatDate(t.date)}\t${t.isExpense ? 'Gider' : 'Gelir'}'
          '\t${t.category.label}\t$note\t$amount');
    }
    return b.toString();
  }

  // ---- Örnek veri ----

  /// Mevcut kayıtları silip son 6 ay için örnek veri yükler.
  void loadSampleData() {
    _items.clear();
    _skipped.clear();
    final rnd = Random(7);
    final today = now;
    final samples = <(Category, double, String)>[
      (Category.kira, 12500, 'Ev kirası'),
      (Category.faturalar, 1450, 'Elektrik ve su'),
      (Category.faturalar, 620, 'İnternet'),
      (Category.market, 2350, 'Haftalık market'),
      (Category.market, 1870, 'Market'),
      (Category.market, 940, 'Manav'),
      (Category.alisveris, 3200, 'Mont'),
      (Category.alisveris, 1650, 'Ayakkabı'),
      (Category.alisveris, 2400, 'Online sipariş'),
      (Category.yemeIcme, 680, 'Akşam yemeği'),
      (Category.yemeIcme, 240, 'Kahve'),
      (Category.yemeIcme, 520, 'Öğle yemekleri'),
      (Category.ulasim, 1300, 'Akaryakıt'),
      (Category.ulasim, 450, 'Kart dolumu'),
      (Category.eglence, 900, 'Konser bileti'),
      (Category.eglence, 350, 'Sinema'),
      (Category.saglik, 560, 'Eczane'),
      (Category.egitim, 750, 'İngilizce kursu'),
    ];

    for (var m = 0; m < 6; m++) {
      final month = DateTime(today.year, today.month - m);
      final lastDay =
          m == 0 ? today.day : DateUtils.getDaysInMonth(month.year, month.month);
      DateTime day(int d) => DateTime(month.year, month.month, min(d, lastDay), 12);

      void add(Category c, double amount, int d, String note, {String? series}) =>
          _items.add(Txn(
            id: newId(),
            amount: amount,
            category: c,
            date: day(d),
            note: note,
            recurring: series != null,
            seriesId: series,
          ));

      // Maaş ve kira tekrarlayan seri olarak eklenir.
      add(Category.maas, 52000, 1, 'Aylık maaş', series: 'ornek-maas');
      if (m % 2 == 0) add(Category.ekGelir, 4500, 15, 'Serbest iş');
      if (m == 0) add(Category.alisveris, 4800, 12, 'Kulaklık');

      for (final (cat, base, note) in samples) {
        if (cat != Category.kira && rnd.nextDouble() < 0.2) continue;
        final factor = cat == Category.kira ? 1.0 : 0.7 + rnd.nextDouble() * 0.7;
        final d = cat == Category.kira ? 2 : 1 + rnd.nextInt(min(lastDay, 28));
        add(cat, (base * factor).roundToDouble(), d, note,
            series: cat == Category.kira ? 'ornek-kira' : null);
      }
    }
    _changed();
  }
}

/// Store'u widget ağacında paylaşır.
class StoreScope extends InheritedNotifier<FinanceStore> {
  const StoreScope({super.key, required FinanceStore store, required super.child})
      : super(notifier: store);

  /// build içinde: değişince widget yeniden çizilir.
  static FinanceStore of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;

  /// Buton/geri çağırma içinde: bağımlılık kaydetmez.
  static FinanceStore read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}
