import 'package:cuzdanim/models.dart';
import 'package:cuzdanim/store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => initializeDateFormatting('tr_TR'));

  late DateTime now;
  FinanceStore makeStore() => FinanceStore(clock: () => now);

  setUp(() {
    now = DateTime(2026, 12, 20, 10);
    SharedPreferences.setMockInitialValues({});
  });

  Txn txn(String id, double amount, Category c, DateTime date,
          {bool recurring = false}) =>
      Txn(id: id, amount: amount, category: c, date: date, recurring: recurring);

  test('ay özeti gelir, gider ve kategori toplamlarını hesaplar', () async {
    final store = makeStore();
    await store.load();
    store
      ..upsert(txn('a', 30000, Category.maas, DateTime(2026, 12, 1)))
      ..upsert(txn('b', 500, Category.market, DateTime(2026, 12, 3)))
      ..upsert(txn('c', 700, Category.market, DateTime(2026, 12, 5)))
      ..upsert(txn('d', 900, Category.alisveris, DateTime(2026, 11, 5)));

    final s = store.current;
    expect(s.income, 30000);
    expect(s.expense, 1200);
    expect(s.byCategory, {Category.market: 1200});
    expect(store.previous.expense, 900);
    expect(store.daysLeft, 12); // 20 → 31 dahil
    expect(store.dailyAllowance, closeTo(28800 / 12, 0.001));
  });

  test('silme ve geri alma', () async {
    final store = makeStore();
    await store.load();
    store.upsert(txn('a', 100, Category.market, now));
    final removed = store.remove('a');
    expect(store.isEmpty, isTrue);
    store.upsert(removed!);
    expect(store.all.single.id, 'a');
  });

  test('kayıtlar cihazda saklanır ve yeniden yüklenir', () async {
    final store = makeStore();
    await store.load();
    store.upsert(txn('a', 123.45, Category.saglik, now));
    await Future<void>.delayed(Duration.zero);

    final again = makeStore();
    await again.load();
    expect(again.all.single.amount, 123.45);
    expect(again.all.single.category, Category.saglik);
  });

  test('bozuk veri uygulamayı çökertmez, sağlam kayıtlar korunur', () async {
    SharedPreferences.setMockInitialValues({
      'cuzdanim.transactions.v1':
          '[{"id":"ok","amount":10,"category":"market","date":"2026-12-01T00:00:00"},'
              '{"id":5},"çöp",{"id":"x","amount":"abc","date":"?"}]',
    });
    final store = makeStore();
    await store.load();
    expect(store.all.map((t) => t.id), ['ok']);

    SharedPreferences.setMockInitialValues({'cuzdanim.transactions.v1': '{bozuk'});
    final broken = makeStore();
    await broken.load();
    expect(broken.isEmpty, isTrue);
  });

  test('örnek veri iki kez yüklenince kayıtlar çoğalmaz', () async {
    final store = makeStore();
    await store.load();
    store.loadSampleData();
    final count = store.all.length;
    store.loadSampleData();
    expect(store.all.length, count);
  });

  group('tekrarlayan kayıtlar', () {
    test('geçmiş tarihli tekrarlayan kayıt bu aya kadar doldurulur', () async {
      final store = makeStore();
      await store.load();
      store.upsert(txn('maas', 40000, Category.maas, DateTime(2026, 10, 15),
          recurring: true));

      final dates = store.all.map((t) => t.date.month).toList()..sort();
      expect(dates, [10, 11, 12]);
      expect(store.all.every((t) => t.seriesId == 'maas'), isTrue);
      expect(store.current.income, 40000);
    });

    test('yeni ay gelince refresh ile eklenir', () async {
      final store = makeStore();
      await store.load();
      store.upsert(txn('kira', 15000, Category.kira, DateTime(2026, 12, 2),
          recurring: true));
      expect(store.all, hasLength(1));

      now = DateTime(2027, 1, 3);
      store.refresh();
      expect(store.all, hasLength(2));
      expect(store.all.last.date, DateTime(2027, 1, 2));
    });

    test('31\'inde başlayan seri kısa aylarda ayın son gününe kayar', () async {
      now = DateTime(2027, 3, 31);
      final store = makeStore();
      await store.load();
      store.upsert(txn('x', 100, Category.faturalar, DateTime(2027, 1, 31),
          recurring: true));
      final days = store.all.map((t) => t.date).toList()..sort();
      expect(days, [DateTime(2027, 1, 31), DateTime(2027, 2, 28), DateTime(2027, 3, 31)]);
    });

    test('silinen kopya geri gelmez', () async {
      final store = makeStore();
      await store.load();
      store.upsert(txn('m', 40000, Category.maas, DateTime(2026, 11, 1),
          recurring: true));
      final december = store.all.firstWhere((t) => t.date.month == 12);
      store.remove(december.id);
      store.refresh();
      expect(store.all.where((t) => t.date.month == 12), isEmpty);

      // ...ama geri alınırsa döner.
      store.upsert(december);
      expect(store.all.where((t) => t.date.month == 12), hasLength(1));
    });

    test('tekrar kapatılınca sonraki aylara eklenmez', () async {
      final store = makeStore();
      await store.load();
      store.upsert(txn('m', 40000, Category.maas, DateTime(2026, 12, 1),
          recurring: true));
      final dec = store.all.single;
      store.upsert(dec.copyWith(recurring: false));

      now = DateTime(2027, 2, 5);
      store.refresh();
      expect(store.all, hasLength(1));
    });
  });

  test('cumulativeDailyExpense bugüne kadar, ileri tarihli kaydı da kapsar', () async {
    final store = makeStore();
    await store.load();
    store
      ..upsert(txn('a', 100, Category.market, DateTime(2026, 12, 2)))
      ..upsert(txn('b', 50, Category.market, DateTime(2026, 12, 25)));
    final values = store.cumulativeDailyExpense();
    expect(values, hasLength(25));
    expect(values[0], 0);
    expect(values[1], 100);
    expect(values.last, 150);
  });

  test('toTsv Excel\'e uygun satırlar üretir', () async {
    final store = makeStore();
    await store.load();
    final t = Txn(
      id: 'a',
      amount: 1250.5,
      category: Category.market,
      date: DateTime(2026, 12, 20),
      note: 'Haftalık\tmarket',
    );
    final tsv = store.toTsv([t]).trim().split('\n');
    expect(tsv.first, 'Tarih\tTür\tKategori\tAçıklama\tTutar');
    expect(tsv.last, '20 Ara 2026\tGider\tMarket\tHaftalık market\t-1250,50');
  });
}
