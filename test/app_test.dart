import 'package:cuzdanim/main.dart';
import 'package:cuzdanim/models.dart';
import 'package:cuzdanim/store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() => initializeDateFormatting('tr_TR'));

  final now = DateTime(2026, 12, 20, 10);

  Future<FinanceStore> pumpApp(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double textScale = 1,
    bool sample = true,
  }) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final store = FinanceStore(clock: () => now);
    await store.load();
    if (sample) store.loadSampleData();
    await tester.pumpWidget(CuzdanimApp(store: store));
    await tester.pumpAndSettle();
    return store;
  }

  Future<void> openTab(WidgetTester tester, String label) async {
    await tester.tap(find.bySemanticsLabel(label));
    await tester.pumpAndSettle();
  }

  testWidgets('örnek veriyle tüm sekmeler hatasız açılır', (tester) async {
    await pumpApp(tester);

    expect(find.text('Cüzdanım'), findsOneWidget);
    expect(find.text('Bu ay kalan'), findsOneWidget);
    // Örnek veride alışveriş gelirin %15'ini aşıyor → uyarı görünmeli.
    expect(find.text('Alışverişe dikkat'), findsOneWidget);

    await openTab(tester, 'Tablo');
    expect(find.byType(DataTable), findsOneWidget);

    await openTab(tester, 'Grafik');
    expect(find.text('Nereye harcadın?'), findsOneWidget);

    await openTab(tester, 'Ayarlar');
    expect(find.text('Akıllı uyarılar'), findsOneWidget);
  });

  testWidgets('küçük ekran + büyük yazıda taşma yok', (tester) async {
    await pumpApp(tester, size: const Size(320, 640), textScale: 1.3);
    for (final tab in ['Tablo', 'Grafik', 'Ayarlar', 'Özet']) {
      await openTab(tester, tab);
      // Taşma olursa Flutter test sırasında hata fırlatır.
      expect(tester.takeException(), isNull, reason: tab);
    }
    await tester.tap(find.bySemanticsLabel('Yeni kayıt ekle'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('boş uygulamada karşılama kartı görünür', (tester) async {
    await pumpApp(tester, sample: false);
    expect(find.text('Hoş geldin'), findsOneWidget);
    expect(find.text('Bu ayın gelirini ekle'), findsOneWidget);
  });

  testWidgets('tuş takımıyla harcama eklenir', (tester) async {
    final store = await pumpApp(tester, sample: false);

    await tester.tap(find.bySemanticsLabel('Yeni kayıt ekle'));
    await tester.pumpAndSettle();

    // Tutar girmeden kaydetmeye çalışınca uyarı
    await tester.tap(find.text('Harcamayı ekle'));
    await tester.pump();
    expect(store.isEmpty, isTrue);

    for (final k in ['1', '2', '5', '0', ',', '5']) {
      await tester.tap(find.text(k).last);
    }
    await tester.pump();
    expect(find.text('₺1.250,5', findRichText: true), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Alışveriş'));
    await tester.pump();
    await tester.tap(find.text('Harcamayı ekle'));
    await tester.pumpAndSettle();

    final t = store.all.single;
    expect(t.amount, 1250.5);
    expect(t.category, Category.alisveris);
    expect(t.isExpense, isTrue);
  });

  testWidgets('sola kaydırınca silinir, "Geri al" ile geri gelir', (tester) async {
    final store = await pumpApp(tester, sample: false);
    store.upsert(Txn(
      id: 'k1',
      amount: 300,
      category: Category.yemeIcme,
      date: now,
      note: 'Kahvaltı',
    ));
    await tester.pumpAndSettle();

    // Kayıt alt menünün arkasında kalmasın diye listeyi yukarı kaydır.
    await tester.drag(find.byType(ListView).first, const Offset(0, -600));
    await tester.pumpAndSettle();
    await tester.drag(find.text('Kahvaltı'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(store.isEmpty, isTrue);
    expect(find.text('"Kahvaltı" silindi'), findsOneWidget);

    await tester.tap(find.text('Geri al'));
    await tester.pumpAndSettle();
    expect(store.all.single.id, 'k1');
  });
}
