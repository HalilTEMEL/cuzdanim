import 'package:flutter/material.dart';

enum TxnType { expense, income }

/// Harcama ve gelir kategorileri.
///
/// [isFixed]: ayda bir ödenen sabit giderler (kira, fatura...). Ay sonu
/// tahmini yapılırken bunlar "harcama hızına" katılmaz.
enum Category {
  market('Market', Icons.shopping_cart_rounded, Color(0xFF1F9D68), TxnType.expense),
  alisveris('Alışveriş', Icons.shopping_bag_rounded, Color(0xFFE0457B), TxnType.expense),
  yemeIcme('Yeme-İçme', Icons.restaurant_rounded, Color(0xFFEE8F2E), TxnType.expense),
  ulasim('Ulaşım', Icons.directions_car_rounded, Color(0xFF3A78E6), TxnType.expense),
  faturalar('Faturalar', Icons.receipt_long_rounded, Color(0xFF8257E6), TxnType.expense,
      isFixed: true),
  kira('Kira', Icons.home_rounded, Color(0xFF233150), TxnType.expense, isFixed: true),
  eglence('Eğlence', Icons.celebration_rounded, Color(0xFFD9A92E), TxnType.expense),
  saglik('Sağlık', Icons.favorite_rounded, Color(0xFF22A9B8), TxnType.expense),
  egitim('Eğitim', Icons.school_rounded, Color(0xFF9A6B4F), TxnType.expense,
      isFixed: true),
  digerGider('Diğer', Icons.more_horiz_rounded, Color(0xFF8E959B), TxnType.expense),

  maas('Maaş', Icons.account_balance_wallet_rounded, Color(0xFF23935F), TxnType.income),
  ekGelir('Ek Gelir', Icons.trending_up_rounded, Color(0xFF1F7A8C), TxnType.income),
  digerGelir('Diğer Gelir', Icons.savings_rounded, Color(0xFFC99A3E), TxnType.income);

  const Category(this.label, this.icon, this.color, this.type, {this.isFixed = false});

  final String label;
  final IconData icon;
  final Color color;
  final TxnType type;
  final bool isFixed;

  static List<Category> forType(TxnType type) =>
      values.where((c) => c.type == type).toList();
}

/// Tek bir gelir ya da gider kaydı.
///
/// Tekrarlayan kayıtlar (maaş, kira...) aynı [seriesId]'yi paylaşır; her ay
/// için ayrı bir kopya oluşturulur. Böylece bir ayın tutarı değiştirilse bile
/// geçmiş aylar etkilenmez.
class Txn {
  const Txn({
    required this.id,
    required this.amount,
    required this.category,
    required this.date,
    this.note = '',
    this.recurring = false,
    this.seriesId,
  });

  final String id;
  final double amount;
  final Category category;
  final DateTime date;
  final String note;

  /// true ise bu kayıt sonraki aylara otomatik kopyalanır.
  final bool recurring;

  /// Aynı tekrarlayan serinin tüm aylık kopyalarında ortak kimlik.
  final String? seriesId;

  TxnType get type => category.type;
  bool get isExpense => type == TxnType.expense;

  /// Listede gösterilecek başlık: açıklama yoksa kategori adı.
  String get title => note.isEmpty ? category.label : note;

  Txn copyWith({
    String? id,
    double? amount,
    Category? category,
    DateTime? date,
    String? note,
    bool? recurring,
    String? seriesId,
  }) =>
      Txn(
        id: id ?? this.id,
        amount: amount ?? this.amount,
        category: category ?? this.category,
        date: date ?? this.date,
        note: note ?? this.note,
        recurring: recurring ?? this.recurring,
        seriesId: seriesId ?? this.seriesId,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'amount': amount,
        'category': category.name,
        'date': date.toIso8601String(),
        'note': note,
        if (recurring) 'recurring': true,
        if (seriesId != null) 'seriesId': seriesId,
      };

  /// Bozuk kayıtta null döner (uygulama çökmez, kayıt atlanır).
  static Txn? tryParse(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final amount = json['amount'];
    final date = DateTime.tryParse('${json['date']}');
    if (id is! String || amount is! num || date == null) return null;
    return Txn(
      id: id,
      amount: amount.toDouble(),
      category: Category.values.firstWhere(
        (c) => c.name == json['category'],
        orElse: () => Category.digerGider,
      ),
      date: date,
      note: json['note'] is String ? json['note'] as String : '',
      recurring: json['recurring'] == true,
      seriesId: json['seriesId'] is String ? json['seriesId'] as String : null,
    );
  }
}
