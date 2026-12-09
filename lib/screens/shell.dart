import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'add_sheet.dart';
import 'finance.dart';
import 'home.dart';
import 'more.dart';
import 'plans.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});

  static void goTo(BuildContext context, int tab) => context.findAncestorStateOfType<_ShellState>()?._go(tab);

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _index = 0;
  void _go(int i) => setState(() => _index = i);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      extendBody: true,
      body: IndexedStack(
        index: _index,
        children: const [HomeScreen(), FinanceScreen(), PlansScreen(), MoreScreen()],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(14, 0, 14, 10),
        child: Container(
          height: 76,
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 7),
          decoration: BoxDecoration(
            color: cs.surface.withValues(alpha: dark ? 0.97 : 0.98),
            borderRadius: BorderRadius.circular(25),
            border: Border.all(color: cs.outline.withValues(alpha: 0.8)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: dark ? 0.28 : 0.09),
                blurRadius: 28,
                spreadRadius: -5,
                offset: const Offset(0, 9),
              ),
            ],
          ),
          child: Row(
            children: [
              _item(0, Icons.home_rounded, Icons.home_outlined, 'Asosiy'),
              _item(1, Icons.account_balance_wallet_rounded, Icons.account_balance_wallet_outlined, 'Moliya'),
              Expanded(
                child: Center(
                  child: Semantics(
                    button: true,
                    label: "Yangi yozuv qo'shish",
                    child: GestureDetector(
                      onTap: () => showAddSheet(context),
                      child: Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xFFDDFB82), AppColors.accent, Color(0xFFB4E34B)],
                          ),
                          borderRadius: BorderRadius.circular(19),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.accent.withValues(alpha: 0.34),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: const Icon(Icons.add_rounded, size: 30, color: AppColors.onAccent),
                      ),
                    ),
                  ),
                ),
              ),
              _item(2, Icons.calendar_month_rounded, Icons.calendar_month_outlined, 'Rejalar'),
              _item(3, Icons.grid_view_rounded, Icons.grid_view_outlined, 'Yana'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _item(int i, IconData on, IconData off, String label) {
    final cs = Theme.of(context).colorScheme;
    final selected = _index == i;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: InkWell(
          borderRadius: BorderRadius.circular(17),
          onTap: () => _go(i),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            padding: const EdgeInsets.symmetric(vertical: 7),
            decoration: BoxDecoration(
              color: selected ? cs.primary.withValues(alpha: 0.12) : Colors.transparent,
              borderRadius: BorderRadius.circular(17),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedScale(
                  scale: selected ? 1.06 : 1,
                  duration: const Duration(milliseconds: 180),
                  child: Icon(selected ? on : off, color: selected ? cs.primary : cs.onSurfaceVariant, size: 22),
                ),
                const SizedBox(height: 3),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: selected ? cs.primary : cs.onSurfaceVariant,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
