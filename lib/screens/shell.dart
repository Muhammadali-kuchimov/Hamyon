import 'dart:ui';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
        minimum: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Row(children: [
          // iOS 26 uslubidagi "shisha" tab bar
          Expanded(
            child: _Glass(
              child: Row(children: [
                _item(0, CupertinoIcons.house_fill, CupertinoIcons.house, 'Asosiy'),
                _item(1, CupertinoIcons.chart_pie_fill, CupertinoIcons.chart_pie, 'Moliya'),
                _item(2, CupertinoIcons.calendar_today, CupertinoIcons.calendar, 'Rejalar'),
                _item(3, CupertinoIcons.square_grid_2x2_fill, CupertinoIcons.square_grid_2x2, 'Yana'),
              ]),
            ),
          ),
          const SizedBox(width: 10),
          GestureDetector(
            onTap: () {
              HapticFeedback.lightImpact();
              showAddSheet(context);
            },
            child: Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: cs.primary,
                shape: BoxShape.circle,
                boxShadow: [BoxShadow(color: cs.primary.withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 6))],
              ),
              child: const Icon(CupertinoIcons.add, size: 28, color: Colors.white),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _item(int i, IconData on, IconData off, String label) {
    final cs = Theme.of(context).colorScheme;
    final sel = _index == i;
    final color = sel ? cs.primary : cs.onSurface.withValues(alpha: 0.75);
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (!sel) HapticFeedback.selectionClick();
          _go(i);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          margin: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: sel ? cs.onSurface.withValues(alpha: 0.08) : Colors.transparent,
            borderRadius: BorderRadius.circular(28),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(sel ? on : off, color: color, size: 23),
              const SizedBox(height: 2),
              Text(label, style: TextStyle(fontSize: 10.5, color: color, fontWeight: sel ? FontWeight.w600 : FontWeight.w500)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Glass extends StatelessWidget {
  final Widget child;
  const _Glass({required this.child});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: 64,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: dark ? 0.4 : 0.10), blurRadius: 24, offset: const Offset(0, 8))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(32),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: dark ? const Color(0xFF1C1C1E).withValues(alpha: 0.72) : Colors.white.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(32),
              border: Border.all(color: dark ? Colors.white.withValues(alpha: 0.10) : Colors.black.withValues(alpha: 0.06), width: 0.5),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
