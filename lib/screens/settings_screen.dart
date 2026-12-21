import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../format.dart';
import '../insights.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Uyarı kurallarının açıklaması, veri işlemleri ve uygulama bilgisi.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<bool> _confirm(
    BuildContext context, {
    required String title,
    required String message,
    required String action,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Vazgeç'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.expense),
            child: Text(action),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  void _toast(BuildContext context, String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final limits = kCategoryLimits.entries
        .map((e) => '${e.key.label} %${(e.value.$1 * 100).round()}')
        .join(', ');

    return ListView(
      padding: EdgeInsets.fromLTRB(
          20, MediaQuery.paddingOf(context).top + 14, 20, 130),
      children: [
        const PageHeader(title: 'Ayarlar', showMonth: false),
        const SectionTitle('Akıllı uyarılar'),
        SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _InfoRow(
                icon: Icons.shield_moon_rounded,
                title: '${formatMoneyShort(kWarningIncomeThreshold)} altı gelirde uyarı yok',
                text: 'Aylık gelirin bu tutarın altındaysa ana ekranda hiçbir uyarı '
                    'gösterilmez.',
              ),
              const Divider(height: 24),
              const _InfoRow(
                icon: Icons.warning_amber_rounded,
                title: 'Gelire göre harcama',
                text: 'Gelirinin %80\'ini harcadığında dikkat, gelirini aştığında '
                    'kırmızı uyarı alırsın. Ayın ilk $kProjectionMinDay gününden sonra, '
                    'harcama hızın ay sonunda geliri aşacak gibiyse önceden haber verilir. '
                    'Kira ve fatura gibi sabit giderler bu tahminde bir kez sayılır.',
              ),
              const Divider(height: 24),
              _InfoRow(
                icon: Icons.shopping_bag_rounded,
                title: 'Kategori sınırları',
                text: 'Gelirine oranla şu sınırlar aşılınca uyarılırsın: $limits.',
              ),
            ],
          ),
        ),
        const SectionTitle('Veriler'),
        SoftCard(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            children: [
              _ActionTile(
                icon: Icons.copy_all_rounded,
                title: 'Tüm kayıtları kopyala',
                subtitle: 'Excel / E-Tablolar\'a yapıştırmak için',
                onTap: store.isEmpty
                    ? null
                    : () async {
                        final rows = [...store.all]
                          ..sort((a, b) => b.date.compareTo(a.date));
                        await Clipboard.setData(ClipboardData(text: store.toTsv(rows)));
                        if (context.mounted) {
                          _toast(context, '${rows.length} kayıt panoya kopyalandı');
                        }
                      },
              ),
              _ActionTile(
                icon: Icons.auto_awesome_rounded,
                title: 'Örnek veri yükle',
                subtitle: 'Son 6 ay için örnek gelir ve giderler',
                onTap: () async {
                  if (!store.isEmpty &&
                      !await _confirm(
                        context,
                        title: 'Örnek veri yüklensin mi?',
                        message: 'Mevcut tüm kayıtların silinip yerine örnek veriler '
                            'yüklenecek.',
                        action: 'Yükle',
                      )) {
                    return;
                  }
                  store.loadSampleData();
                  if (context.mounted) _toast(context, 'Örnek veriler yüklendi');
                },
              ),
              _ActionTile(
                icon: Icons.delete_sweep_rounded,
                title: 'Tüm verileri sil',
                subtitle: '${store.all.length} kayıt',
                destructive: true,
                onTap: store.isEmpty
                    ? null
                    : () async {
                        if (await _confirm(
                          context,
                          title: 'Tüm veriler silinsin mi?',
                          message: 'Bu işlem geri alınamaz.',
                          action: 'Sil',
                        )) {
                          store.clearAll();
                          if (context.mounted) _toast(context, 'Tüm kayıtlar silindi');
                        }
                      },
              ),
            ],
          ),
        ),
        const SectionTitle('Hakkında'),
        const SoftCard(
          child: _InfoRow(
            icon: Icons.lock_rounded,
            title: 'Verilerin sadece bu cihazda',
            text: 'Cüzdanım hiçbir sunucuya veri göndermez; tüm kayıtlar telefonunda '
                'saklanır. Uygulamayı silersen kayıtlar da silinir.',
          ),
        ),
        const SizedBox(height: 20),
        const Center(
          child: Text('Cüzdanım · sürüm 1.0.0',
              style: TextStyle(color: AppColors.faint, fontSize: 12)),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.title, required this.text});

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.goldSoft,
            borderRadius: BorderRadius.circular(Radii.sm),
          ),
          child: Icon(icon, size: 20, color: AppColors.gold),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 3),
              Text(text,
                  style: const TextStyle(
                      color: AppColors.muted, fontSize: 13, height: 1.4)),
            ],
          ),
        ),
      ],
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.destructive = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final color = destructive ? AppColors.expense : AppColors.primary;
    return ListTile(
      enabled: onTap != null,
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18),
      leading: Icon(icon, color: onTap == null ? AppColors.faint : color),
      title: Text(title,
          style: TextStyle(
              fontWeight: FontWeight.w700,
              color: destructive ? AppColors.expense : null)),
      subtitle: Text(subtitle,
          style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
      trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.faint),
    );
  }
}
