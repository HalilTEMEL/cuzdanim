# Cüzdanım

Kişisel gelir ve giderlerini takip etmek için sade, modern bir Flutter uygulaması.
Harcamalarını tabloda ve grafiklerde görürsün; gelirine göre fazla harcadığında
ana ekranda seni uyarır.

<p align="center">
  <img src="docs/screenshots/01_ozet.png" width="200" alt="Özet ekranı">
  <img src="docs/screenshots/07_kayit_ekle.png" width="200" alt="Kayıt ekleme">
  <img src="docs/screenshots/03_tablo.png" width="200" alt="Tablo">
  <img src="docs/screenshots/04_grafik.png" width="200" alt="Grafikler">
</p>

## Özellikler

- **Özet ekranı:** bu ay kalan bakiye, gelir/gider, gelirin yüzde kaçının
  harcandığı, günlük bütçe ve birikim oranı.
- **Akıllı uyarılar:** gelire göre aşırı harcama, ay sonu tahmini ve kategori
  sınırları (aşağıda ayrıntılı).
- **Hızlı kayıt:** uygulamanın kendi tuş takımı, kaydırılabilir kategori şeridi,
  "Bugün / Dün / Tarih" kısayolları.
- **Her ay tekrarla:** maaş, kira, abonelik gibi düzenli kalemler her ay
  otomatik eklenir. Tek bir ayı silmek seriyi bozmaz.
- **Tablo:** arama, gelir/gider ve kategori filtreleri, tarihe, kategoriye ve
  tutara göre sıralama, toplam satırı. **Excel'e kopyala** düğmesiyle tablo
  doğrudan Excel ya da Google E-Tablolar'a yapıştırılabilir.
- **Grafikler:** kategori dağılımı (halka grafik), son 6 ayın gelir-gider
  karşılaştırması, ay içi harcama birikimi ve gelir çizgisi, geçen aya göre
  değişim yüzdeleri.
- **Kaydırarak sil, geri al:** yanlışlıkla silinen kayıt tek dokunuşla geri gelir.
- **Gizlilik:** veriler sadece cihazda saklanır; hiçbir sunucuya gönderilmez.

## Akıllı uyarılar

Uyarılar yalnızca o ayın geliri **₺24.000 ve üzerindeyse** gösterilir. Bunun
altındaki gelirlerde ana ekranda hiçbir uyarı ya da öneri çıkmaz.

| Durum | Uyarı |
| --- | --- |
| Harcama ≥ gelir | Kırmızı: "Gelirini aştın" |
| Harcama ≥ gelirin %80'i | Turuncu: "Gelirinin %85'ini harcadın" |
| Ayın 7. gününden sonra, bu hızla ay sonunda gelir aşılacaksa | Turuncu: "Bu hızla gelirini aşabilirsin" |
| Alışveriş ≥ gelirin %15'i (%25'te kırmızı) | "Alışverişe dikkat" / "Çok fazla alışveriş yaptın" |
| Yeme-İçme ≥ %15 (%22'de kırmızı) | "Yeme-İçme harcamaların yüksek" |
| Eğlence ≥ %10 (%18'de kırmızı) | "Eğlence harcamaların yüksek" |
| Hiç uyarı yoksa ve harcama < %50 | Yeşil: "Harika gidiyorsun" |

Ay sonu tahmininde kira, fatura ve eğitim gibi **sabit giderler bir kez**
sayılır; sadece değişken harcamalar günlük hıza göre ay sonuna taşınır. Böylece
ayın başında kirayı ödemek yanlış alarma yol açmaz.

Eşik ve sınırlar [`lib/insights.dart`](lib/insights.dart) dosyasının başında
sabit olarak tanımlıdır; kolayca değiştirilebilir.

## Çalıştırma

Gereksinim: [Flutter](https://docs.flutter.dev/get-started/install) 3.44 veya üzeri.

```bash
flutter pub get
flutter run
```

İlk açılışta **Örnek verilerle keşfet** düğmesine basarak uygulamayı son 6 aylık
örnek verilerle deneyebilirsin. Ayarlar sekmesinden örnek verileri silebilirsin.

## Proje yapısı

```
lib/
├── main.dart              Uygulama girişi, tema, alt menülü iskelet
├── theme.dart             Renk paleti, yazı stilleri, ortak kart bileşeni
├── models.dart            Kategori ve Txn (gelir/gider kaydı) modeli
├── store.dart             FinanceStore: kayıtlar, saklama, ay özetleri, tekrarlayan kayıtlar
├── insights.dart          Gelire göre uyarı kuralları (saf fonksiyonlar)
├── format.dart            ₺ ve tarih biçimleri, Türkçe sayı ekleri (%56'sı, %85'ini)
├── amount_input.dart      Tuş takımı ile tutar girme mantığı
├── screens/
│   ├── home_screen.dart       Özet
│   ├── table_screen.dart      Tablo
│   ├── charts_screen.dart     Grafikler
│   └── settings_screen.dart   Ayarlar
└── widgets/
    ├── common.dart        Ay seçici, kayıt satırı, boş durum, sayaç animasyonu...
    ├── nav_bar.dart       Ortasında + olan yüzen alt menü
    └── txn_sheet.dart     Kayıt ekleme/düzenleme paneli ve tuş takımı
```

**Durum yönetimi:** `FinanceStore` bir `ChangeNotifier`'dır ve `StoreScope`
(`InheritedNotifier`) ile ağaca dağıtılır. Ekranlar `StoreScope.of(context)` ile
okur, butonlar ise `StoreScope.read(context)` ile değişiklik yapar. Ek bir
paket gerekmez.

**Saklama:** kayıtlar JSON olarak `shared_preferences` içinde tutulur. Bozuk
ya da eksik bir kayıt uygulamayı çökertmez, sadece atlanır.

## Testler

```bash
flutter test
```

- `test/insights_test.dart`: uyarı kuralları ve 24.000 TL eşiği
- `test/store_test.dart`: özetler, saklama, bozuk veri, tekrarlayan kayıtlar
- `test/format_test.dart`: Türkçe ekler, para biçimi, tuş takımı mantığı
- `test/app_test.dart`: uçtan uca akışlar, küçük ekran ve büyük yazıda taşma kontrolü

### Ekran görüntüleri ve uygulama ikonu

README'deki görseller ve ikon kaynakları testlerle üretilir:

```bash
flutter test --update-goldens --dart-define=SCREENSHOTS=true test/screenshots_test.dart
dart run flutter_launcher_icons
```

## Tasarım

- Krem zemin (`#F7F3EC`), koyu zümrüt ana renk (`#1D4A39`), altın vurgu (`#C99A3E`).
  Uygulama bilinçli olarak yalnızca açık temayla tasarlandı.
- Yazı tipi: [Plus Jakarta Sans](https://github.com/tokotype/PlusJakartaSans)
  (SIL Open Font License, [`assets/fonts/OFL.txt`](assets/fonts/OFL.txt)).
  Tutarlarda rakamlar alt alta hizalı dursun diye eş genişlikli (tabular) rakamlar kullanılır.
- Dokunma geri bildirimi (titreşim), sayarak artan tutarlar, ekran okuyucu etiketleri.
