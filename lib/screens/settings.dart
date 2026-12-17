import 'package:flutter/cupertino.dart';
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

    final mutedC = cs.onSurfaceVariant;
    Widget ic(IconData i, Color c) => IconTile(icon: i, color: c);

    return Scaffold(
      appBar: AppBar(title: const Text('Sozlamalar')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
        children: [
          GroupedSection(dividerIndent: 76, children: [
            InkWell(
              onTap: () => _editText(context, 'Ism', store.name, (v) => store.name = v),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(children: [
                  Container(
                    width: 52,
                    height: 52,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(shape: BoxShape.circle, gradient: AppColors.cardGradient),
                    child: Text(store.name.isEmpty ? '🙂' : store.name[0].toUpperCase(),
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 22)),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(store.name.isEmpty ? 'Ismingiz' : store.name,
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 20, letterSpacing: -0.4)),
                      Text("Ismni o'zgartirish", style: muted),
                    ]),
                  ),
                  Icon(CupertinoIcons.chevron_right, size: 16, color: mutedC.withValues(alpha: 0.55)),
                ]),
              ),
            ),
          ]),
          GroupedSection(header: ' ', children: [
            GroupedTile(
              leading: ic(CupertinoIcons.star_fill, const Color(0xFFFFB300)),
              title: 'Hamyon Premium',
              value: store.isPremium ? 'Faol' : "Yo'q",
              onTap: () => push(context, const SubscriptionScreen()),
            ),
          ]),
          GroupedSection(header: "Ko'rinish", children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  ic(CupertinoIcons.circle_lefthalf_fill, AppColors.task),
                  const SizedBox(width: 14),
                  const Text('Mavzu', style: TextStyle(fontSize: 17, letterSpacing: -0.4)),
                ]),
                const SizedBox(height: 12),
                SegmentTabs(
                  labels: const ['Avto', 'Yorug\'', "Qorong'i"],
                  index: const [ThemeMode.system, ThemeMode.light, ThemeMode.dark].indexOf(store.themeMode),
                  onChanged: (i) => store.themeMode = const [ThemeMode.system, ThemeMode.light, ThemeMode.dark][i],
                ),
              ]),
            ),
            GroupedTile(
              leading: ic(CupertinoIcons.money_dollar_circle_fill, AppColors.income),
              title: 'Asosiy valyuta',
              value: store.currency,
              onTap: () async {
                final v = await pickOption<String>(context, 'Asosiy valyuta', [for (final c in currencies) (c, c)], store.currency);
                if (v != null) store.currency = v;
              },
            ),
            GroupedTile(
              leading: ic(CupertinoIcons.eye_slash_fill, const Color(0xFF8E8E93)),
              title: 'Balansni yashirish',
              trailing: Switch(value: store.hideBalance, onChanged: (v) => store.hideBalance = v),
            ),
          ]),
          GroupedSection(
            header: 'Valyuta kurslari',
            footer: "Boshqa valyutadagi yozuvlarni jamlash uchun. Taxminiy qiymatlar — o'zingiz yangilang.",
            dividerIndent: 14,
            children: [
              for (final c in currencies.where((c) => c != 'UZS'))
                GroupedTile(
                  title: '1 $c',
                  value: "${fmtNum(store.rates[c] ?? 0, decimals: 2)} so'm",
                  onTap: () => _editText(context, '1 $c necha so\'m?', fmtInput(store.rates[c] ?? 0), (v) {
                    final r = parseAmountInput(v);
                    if (r != null && r > 0) store.setRate(c, r);
                  }, number: true),
                ),
            ],
          ),
          GroupedSection(header: 'Eslatmalar', children: [
            GroupedTile(
              leading: ic(CupertinoIcons.bell_fill, AppColors.expense),
              title: 'Bildirishnomalarga ruxsat',
              subtitle: 'Vazifa, qarz muddati va tadbirlar uchun',
              onTap: () async {
                await Notifier.instance.requestPermission();
                if (context.mounted) toast(context, "So'rov yuborildi");
              },
            ),
          ]),
          GroupedSection(
            header: 'Sinxronlash',
            footer: "Ilova internetsiz ishlaydi. Server manzilini kiritsangiz, ma'lumotlar zaxiralanadi va boshqa telefonlaringiz bilan bir xil bo'ladi.",
            children: [
              GroupedTile(
                leading: ic(CupertinoIcons.cloud_fill, AppColors.teal),
                title: 'Server manzili',
                subtitle: store.serverUrl.isEmpty ? "Sozlanmagan — faqat telefonda" : store.serverUrl,
                onTap: () => _editText(context, 'Server manzili', store.serverUrl.isEmpty ? 'https://' : store.serverUrl, (v) {
                  store.serverUrl = v == 'https://' ? '' : v;
                }),
              ),
              GroupedTile(
                leading: ic(CupertinoIcons.lock_fill, const Color(0xFF636366)),
                title: 'Sinxron kaliti',
                subtitle: '${store.syncKey.substring(0, 8)}… — boshqa telefonga shu kalitni kiriting',
                trailing: IconButton(
                  icon: Icon(CupertinoIcons.doc_on_doc, color: cs.primary, size: 20),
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
              GroupedTile(
                leading: store.syncing
                    ? const SizedBox(width: 30, height: 30, child: CupertinoActivityIndicator())
                    : ic(CupertinoIcons.arrow_2_circlepath, store.syncError != null ? AppColors.expense : AppColors.income),
                title: 'Hozir sinxronlash',
                titleColor: store.serverUrl.isEmpty ? mutedC : null,
                subtitle: store.syncError ?? (store.lastSync == null ? 'Hali sinxronlanmagan' : 'Oxirgi: ${fmtDue(store.lastSync!)}'),
                onTap: store.serverUrl.isEmpty || store.syncing
                    ? null
                    : () async {
                        final ok = await store.syncNow();
                        if (context.mounted) toast(context, ok ? 'Sinxronlandi ✓' : (store.syncError ?? 'Xatolik'));
                      },
              ),
            ],
          ),
          GroupedSection(header: 'Zaxira nusxa', children: [
            GroupedTile(
              leading: ic(CupertinoIcons.square_arrow_up_fill, AppColors.accent),
              title: 'Nusxa olish (buferga)',
              subtitle: 'JSON — xohlagan joyga saqlab qo\'ying',
              onTap: () {
                Clipboard.setData(ClipboardData(text: store.exportJson()));
                toast(context, 'Barcha maʼlumotlar buferga nusxalandi');
              },
            ),
            GroupedTile(
              leading: ic(CupertinoIcons.square_arrow_down_fill, AppColors.task),
              title: 'Tiklash (buferdan)',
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
          GroupedSection(header: ' ', footer: 'Serverdagi nusxaga tegilmaydi.', dividerIndent: 14, children: [
            GroupedTile(
              title: "Telefondagi ma'lumotlarni o'chirish",
              titleColor: AppColors.expense,
              trailing: const SizedBox.shrink(),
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
    disposeLater(c);
    if (ok == true) onSave(v);
  }
}
