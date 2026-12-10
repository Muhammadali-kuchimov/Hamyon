import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../services/notifications.dart';
import '../state/store.dart';
import 'subscription_screen.dart';
import '../widgets/common.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final cs = Theme.of(context).colorScheme;
    final muted = TextStyle(color: cs.onSurfaceVariant, fontSize: 13);

    Widget group(List<Widget> children) => AppCard(padding: const EdgeInsets.symmetric(vertical: 4), child: Column(children: children));

    return Scaffold(
      appBar: AppBar(title: const Text('Sozlamalar')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 40),
        children: [
          group([
            ListTile(
              leading: CircleAvatar(
                backgroundColor: AppColors.accent,
                child: Text(store.name.isEmpty ? '🙂' : store.name[0].toUpperCase(),
                    style: const TextStyle(color: AppColors.onAccent, fontWeight: FontWeight.w800)),
              ),
              title: Text(store.name.isEmpty ? 'Ismingiz' : store.name, style: const TextStyle(fontWeight: FontWeight.w700)),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () => _editText(context, 'Ism', store.name, (v) => store.name = v),
            ),
          ]),
          const SectionTitle('Obuna va xizmatlar'),
          group([
            ListTile(
              leading: const Icon(Icons.workspace_premium_rounded),
              title: const Text('Hamyon Premium'),
              subtitle: Text(store.isPremium ? 'Premium faol · ${store.subscriptionDaysRemaining} kun qoldi' : 'Bepul tarif · Premium imkoniyatlari', style: muted),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SubscriptionScreen())),
            ),
          ]),
          const SectionTitle("Ko'rinish"),
          group([
            ListTile(
              leading: const Icon(Icons.payments_outlined),
              title: const Text('Asosiy valyuta'),
              trailing: DropdownButton<String>(
                value: store.currency,
                underline: const SizedBox.shrink(),
                items: [for (final c in currencies) DropdownMenuItem(value: c, child: Text(c))],
                onChanged: (v) => store.currency = v ?? store.currency,
              ),
            ),
            ListTile(
              leading: const Icon(Icons.contrast_rounded),
              title: const Text('Mavzu'),
              trailing: DropdownButton<ThemeMode>(
                value: store.themeMode,
                underline: const SizedBox.shrink(),
                items: const [
                  DropdownMenuItem(value: ThemeMode.dark, child: Text("Qorong'i")),
                  DropdownMenuItem(value: ThemeMode.light, child: Text('Yorug')),
                  DropdownMenuItem(value: ThemeMode.system, child: Text('Telefondagidek')),
                ],
                onChanged: (v) => store.themeMode = v ?? ThemeMode.dark,
              ),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.visibility_off_outlined),
              title: const Text('Balansni yashirish'),
              value: store.hideBalance,
              onChanged: (v) => store.hideBalance = v,
            ),
          ]),
          const SectionTitle('Valyuta kurslari'),
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text("Boshqa valyutadagi yozuvlarni jamlash uchun. Taxminiy qiymatlar — o'zingiz yangilang.", style: muted),
          ),
          group([
            for (final c in currencies.where((c) => c != 'UZS'))
              ListTile(
                title: Text('1 $c'),
                trailing: Text("${fmtNum(store.rates[c] ?? 0, decimals: 2)} so'm", style: const TextStyle(fontWeight: FontWeight.w700)),
                onTap: () => _editText(context, '1 $c necha so\'m?', fmtInput(store.rates[c] ?? 0), (v) {
                  final r = parseAmountInput(v);
                  if (r != null && r > 0) store.setRate(c, r);
                }, number: true),
              ),
          ]),
          const SectionTitle('Eslatmalar'),
          group([
            ListTile(
              leading: const Icon(Icons.notifications_active_outlined),
              title: const Text('Bildirishnomalarga ruxsat'),
              subtitle: Text('Vazifa, qarz muddati va tadbirlar uchun', style: muted),
              onTap: () async {
                await Notifier.instance.requestPermission();
                if (context.mounted) toast(context, "So'rov yuborildi");
              },
            ),
          ]),
          const SectionTitle('Sinxronlash (bir nechta qurilma)'),
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              "Ilova internetsiz ishlaydi. Server manzilini kiritsangiz, ma'lumotlar zaxiralanadi va boshqa telefonlaringiz bilan bir xil bo'ladi.",
              style: muted,
            ),
          ),
          group([
            ListTile(
              leading: const Icon(Icons.dns_outlined),
              title: const Text('Server manzili'),
              subtitle: Text(store.serverUrl.isEmpty ? "Sozlanmagan — faqat telefonda" : store.serverUrl, style: muted),
              onTap: () => _editText(context, 'Server manzili', store.serverUrl.isEmpty ? 'https://' : store.serverUrl, (v) {
                store.serverUrl = v == 'https://' ? '' : v;
              }),
            ),
            ListTile(
              leading: const Icon(Icons.key_outlined),
              title: const Text('Sinxron kaliti'),
              subtitle: Text('${store.syncKey.substring(0, 8)}… — boshqa telefonga shu kalitni kiriting', style: muted),
              trailing: IconButton(
                icon: const Icon(Icons.copy_rounded),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: store.syncKey));
                  toast(context, 'Kalit nusxalandi. Uni hech kimga bermang.');
                },
              ),
              onTap: () => _editText(context, 'Boshqa qurilmadagi kalit', '', (v) async {
                if (!context.mounted) return;
                if (v.trim().length < 24) {
                  toast(context, "Kalit noto'g'ri");
                  return;
                }
                if (await confirm(context, 'Kalit almashtirilsinmi?',
                    body: "Shu telefondagi ma'lumotlar yangi kalitdagi ma'lumotlar bilan birlashtiriladi.", ok: 'Almashtirish')) {
                  store.syncKey = v;
                }
              }),
            ),
            ListTile(
              leading: store.syncing
                  ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
                  : Icon(Icons.sync_rounded, color: store.syncError != null ? AppColors.expense : null),
              title: const Text('Hozir sinxronlash'),
              subtitle: Text(
                store.syncError ?? (store.lastSync == null ? 'Hali sinxronlanmagan' : 'Oxirgi: ${fmtDue(store.lastSync!)}'),
                style: TextStyle(color: store.syncError != null ? AppColors.expense : cs.onSurfaceVariant, fontSize: 13),
              ),
              enabled: store.serverUrl.isNotEmpty && !store.syncing,
              onTap: () async {
                final ok = await store.syncNow();
                if (context.mounted) toast(context, ok ? 'Sinxronlandi ✓' : (store.syncError ?? 'Xatolik'));
              },
            ),
          ]),
          const SectionTitle('Zaxira nusxa'),
          group([
            ListTile(
              leading: const Icon(Icons.upload_outlined),
              title: const Text('Nusxa olish (buferga)'),
              subtitle: Text('JSON — xohlagan joyga saqlab qo\'ying', style: muted),
              onTap: () {
                Clipboard.setData(ClipboardData(text: store.exportJson()));
                toast(context, 'Barcha maʼlumotlar buferga nusxalandi');
              },
            ),
            ListTile(
              leading: const Icon(Icons.download_outlined),
              title: const Text('Tiklash (buferdan)'),
              onTap: () async {
                final data = await Clipboard.getData(Clipboard.kTextPlain);
                final text = data?.text ?? '';
                if (!context.mounted) return;
                try {
                  final n = await store.importJson(text);
                  if (context.mounted) toast(context, '$n ta yozuv tiklandi');
                } catch (_) {
                  if (context.mounted) toast(context, "Buferda to'g'ri zaxira nusxa topilmadi");
                }
              },
            ),
          ]),
          const SectionTitle('Xavfli hudud'),
          group([
            ListTile(
              leading: const Icon(Icons.delete_forever_outlined, color: AppColors.expense),
              title: const Text("Telefondagi ma'lumotlarni o'chirish", style: TextStyle(color: AppColors.expense)),
              subtitle: Text("Serverdagi nusxaga tegilmaydi", style: muted),
              onTap: () async {
                if (await confirm(context, "Hammasi o'chirilsinmi?", body: "Bu amalni qaytarib bo'lmaydi. Avval zaxira nusxa oling.")) {
                  await store.wipeAll();
                  if (context.mounted) toast(context, "O'chirildi");
                }
              },
            ),
          ]),
          Gap.l,
          Center(child: Text('Hamyon 1.0', style: muted)),
        ],
      ),
    );
  }

  Future<void> _editText(BuildContext context, String title, String initial, void Function(String) onSave, {bool number = false}) async {
    final c = TextEditingController(text: initial);
    final ok = await showSheet<bool>(
      context,
      Builder(
        builder: (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, style: Theme.of(ctx).textTheme.titleLarge),
          Gap.m,
          TextField(
            controller: c,
            autofocus: true,
            keyboardType: number ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
            inputFormatters: number ? [ThousandsFormatter()] : null,
            onSubmitted: (_) => Navigator.pop(ctx, true),
          ),
          Gap.l,
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Saqlash')),
        ]),
      ),
    );
    final v = c.text;
    c.dispose();
    if (ok == true) onSave(v);
  }
}
