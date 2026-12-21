/// Cüzdanım — kişisel gelir/gider takip uygulaması.
///
/// Uygulama yapısı:
/// - [FinanceStore] (store.dart): tüm kayıtlar, cihazda saklama, ay özetleri.
/// - [StoreScope]: store'u widget ağacına dağıtır; değişince ekranlar yenilenir.
/// - screens/: Özet, Tablo, Grafikler ve Ayarlar sekmeleri.
/// - widgets/: ortak bileşenler, alt menü ve kayıt ekleme paneli.
/// - insights.dart: gelire göre uyarı kuralları (saf fonksiyon, test edilebilir).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import 'screens/charts_screen.dart';
import 'screens/home_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/table_screen.dart';
import 'store.dart';
import 'theme.dart';
import 'widgets/nav_bar.dart';
import 'widgets/txn_sheet.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Tarih ve para biçimleri için Türkçe yerel ayarlar.
  Intl.defaultLocale = 'tr_TR';
  await initializeDateFormatting('tr_TR');

  // Açık renkli tema: durum çubuğu ikonları koyu olsun.
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    statusBarBrightness: Brightness.light,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.dark,
  ));

  final store = FinanceStore();
  await store.load();
  runApp(CuzdanimApp(store: store));
}

class CuzdanimApp extends StatelessWidget {
  const CuzdanimApp({super.key, required this.store});

  final FinanceStore store;

  @override
  Widget build(BuildContext context) {
    return StoreScope(
      store: store,
      child: MaterialApp(
        title: 'Cüzdanım',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        themeMode: ThemeMode.light, // Bilinçli olarak sadece açık tema.
        locale: const Locale('tr', 'TR'),
        supportedLocales: const [Locale('tr', 'TR')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const RootShell(),
      ),
    );
  }
}

/// Alt menülü ana iskelet. Sekmeler [IndexedStack] ile tutulur; böylece
/// sekme değiştirince kaydırma konumu ve filtreler kaybolmaz.
class RootShell extends StatefulWidget {
  const RootShell({super.key});

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> with WidgetsBindingObserver {
  int _index = 0;

  static const _items = [
    NavItem('Özet', Icons.space_dashboard_outlined, Icons.space_dashboard_rounded),
    NavItem('Tablo', Icons.table_chart_outlined, Icons.table_chart_rounded),
    NavItem('Grafik', Icons.pie_chart_outline_rounded, Icons.pie_chart_rounded),
    NavItem('Ayarlar', Icons.tune_outlined, Icons.tune_rounded),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Uygulama arka plandan dönünce: yeni aya girildiyse tekrarlayan
  /// kayıtları ekle ve "bugün"e bağlı hesapları yenile.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) StoreScope.read(context).refresh();
  }

  void _go(int i) => setState(() => _index = i);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true, // İçerik yüzen menünün arkasından kayabilsin.
      body: IndexedStack(
        index: _index,
        children: [
          HomeScreen(onSeeAll: () => _go(1)),
          const TableScreen(),
          const ChartsScreen(),
          const SettingsScreen(),
        ],
      ),
      bottomNavigationBar: FloatingNavBar(
        items: _items,
        index: _index,
        onChanged: _go,
        onAdd: () => showTxnSheet(context),
      ),
    );
  }
}
