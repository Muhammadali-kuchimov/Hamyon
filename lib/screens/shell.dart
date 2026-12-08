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
    return Scaffold(
      extendBody: true,
      body: IndexedStack(
        index: _index,
        children: const [HomeScreen(), FinanceScreen(), PlansScreen(), MoreScreen()],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(14, 0, 14, 10),
        child: Container(
          height: 70,
          decoration: BoxDecoration(
            color: cs.surface.withValues(alpha: 0.96),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: cs.outline),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 24, offset: const Offset(0, 8))],
          ),
          child: Row(
            children: [
              _item(0, Icons.home_rounded, Icons.home_outlined, 'Asosiy'),
              _item(1, Icons.insights_rounded, Icons.insights_outlined, 'Moliya'),
              Expanded(
                child: Center(
                  child: GestureDetector(
                    onTap: () => showAddSheet(context),
                    child: Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: AppColors.accent,
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: [BoxShadow(color: AppColors.accent.withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 6))],
                      ),
                      child: const Icon(Icons.add_rounded, size: 30, color: AppColors.onAccent),
                    ),
                  ),
                ),
              ),
              _item(2, Icons.event_note_rounded, Icons.event_note_outlined, 'Rejalar'),
              _item(3, Icons.grid_view_rounded, Icons.grid_view_outlined, 'Yana'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _item(int i, IconData on, IconData off, String label) {
    final cs = Theme.of(context).colorScheme;
    final sel = _index == i;
    final color = sel ? cs.primary : cs.onSurfaceVariant;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _go(i),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(sel ? on : off, color: color, size: 24),
            const SizedBox(height: 3),
            Text(label, style: TextStyle(fontSize: 11.5, color: color, fontWeight: sel ? FontWeight.w700 : FontWeight.w500)),
          ],
        ),
      ),
    );
  }
}
