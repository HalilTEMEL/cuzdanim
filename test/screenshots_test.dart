// README için ekran görüntüsü üretir. Normal `flutter test` çalışmasında atlanır.
//
// Yeniden üretmek için:
//   flutter test --update-goldens --dart-define=SCREENSHOTS=true test/screenshots_test.dart
//
// Görseller docs/screenshots/ klasörüne yazılır.
import 'package:cuzdanim/main.dart';
import 'package:cuzdanim/store.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _enabled = bool.fromEnvironment('SCREENSHOTS');

/// Testlerde varsayılan font kutucuklardan oluşur; gerçek fontları yükle.
Future<void> _loadFonts() async {
  Future<void> family(String name, List<String> assets) async {
    final loader = FontLoader(name);
    for (final a in assets) {
      loader.addFont(rootBundle.load(a));
    }
    await loader.load();
  }

  await family('Jakarta', [
    for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold'])
      'assets/fonts/PlusJakartaSans-$w.ttf',
  ]);
  await family('MaterialIcons', ['fonts/MaterialIcons-Regular.otf']);
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('tr_TR');
    await _loadFonts();
  });

  Future<void> shot(WidgetTester tester, String name) async {
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../docs/screenshots/$name.png'),
    );
  }

  Future<void> setUpApp(WidgetTester tester, {bool sample = true}) async {
    debugDisableShadows = false; // gerçek, yumuşak gölgeler (test sonunda geri alınır)
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    tester.view.padding = const FakeViewPadding(top: 47 * 2, bottom: 34 * 2);
    addTearDown(tester.view.reset);

    final store = FinanceStore(clock: () => DateTime(2026, 12, 20, 10));
    await store.load();
    if (sample) store.loadSampleData();
    await tester.pumpWidget(CuzdanimApp(store: store));
    await tester.pumpAndSettle();
  }

  Future<void> tab(WidgetTester tester, String label) async {
    await tester.tap(find.bySemanticsLabel(label));
    await tester.pumpAndSettle();
  }

  Future<void> scroll(WidgetTester tester, double dy) async {
    final list = find.byType(ListView).hitTestable().first;
    await tester.drag(list, Offset(0, -dy));
    await tester.pumpAndSettle();
  }

  testWidgets('ekran görüntüleri', skip: !_enabled, (tester) async {
    await setUpApp(tester);
    await shot(tester, '01_ozet');
    await scroll(tester, 760);
    await shot(tester, '02_ozet_devam');

    await tab(tester, 'Tablo');
    await shot(tester, '03_tablo');

    await tab(tester, 'Grafik');
    await shot(tester, '04_grafik');
    await scroll(tester, 820);
    await shot(tester, '05_grafik_devam');

    await tab(tester, 'Ayarlar');
    await shot(tester, '06_ayarlar');

    await tester.tap(find.bySemanticsLabel('Yeni kayıt ekle'));
    await tester.pumpAndSettle();
    for (final k in ['8', '5', '0']) {
      await tester.tap(find.text(k).last);
    }
    await tester.pumpAndSettle();
    await shot(tester, '07_kayit_ekle');
    debugDisableShadows = true;
  });

  testWidgets('karşılama ekranı', skip: !_enabled, (tester) async {
    await setUpApp(tester, sample: false);
    await shot(tester, '08_karsilama');
    debugDisableShadows = true;
  });

  // Uygulama ikonu kaynakları (assets/icon/). Ardından:
  //   dart run flutter_launcher_icons
  testWidgets('uygulama ikonu', skip: !_enabled, (tester) async {
    tester.view.physicalSize = const Size(1024, 1024);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Future<void> render(String file, {required bool background}) async {
      await tester.pumpWidget(RepaintBoundary(child: _AppIcon(background: background)));
      await expectLater(
        find.byType(RepaintBoundary).first,
        matchesGoldenFile('../assets/icon/$file'),
      );
    }

    await render('icon.png', background: true); // iOS / eski Android / web
    await render('foreground.png', background: false); // Android uyarlanabilir ikon
  });
}

/// Zümrüt degrade zemin üzerinde altın cüzdan. [background] false ise sadece
/// ön plan çizilir (Android, zemini ve kırpma şeklini kendisi uygular).
class _AppIcon extends StatelessWidget {
  const _AppIcon({required this.background});

  final bool background;

  @override
  Widget build(BuildContext context) {
    // Android uyarlanabilir ikonda güvenli alan merkezdeki %66'lık bölgedir.
    final scale = background ? 1.0 : 0.72;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        width: 1024,
        height: 1024,
        decoration: background
            ? const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF143628), Color(0xFF1D4A39), Color(0xFF2E7A57)],
                  stops: [0, 0.45, 1],
                ),
              )
            : null,
        child: Center(
          child: Transform.scale(
            scale: scale,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 640,
                  height: 640,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFFC99A3E).withValues(alpha: 0.55),
                      width: 14,
                    ),
                  ),
                ),
                const Icon(
                  Icons.account_balance_wallet_rounded,
                  size: 400,
                  color: Color(0xFFE2BD6A),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
