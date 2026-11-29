import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:crystal_pay/core/icons/phosphor.dart';

import '../core/widgets/buttons.dart';
import 'theme.dart';

/// Four-tab bottom bar from the approved designs: Home · Shop · Bills · More.
/// Floating pill: the active tab fills with brand purple and shows its label.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  static const _items = <_NavItem>[
    _NavItem('Home', PhosphorIconsRegular.house, PhosphorIconsFill.house),
    _NavItem('Shop', PhosphorIconsRegular.shoppingBagOpen, PhosphorIconsFill.shoppingBagOpen),
    _NavItem('Bills', PhosphorIconsRegular.receipt, PhosphorIconsFill.receipt),
    _NavItem('More', PhosphorIconsRegular.squaresFour, PhosphorIconsFill.squaresFour),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: shell,
      extendBody: false,
      bottomNavigationBar: ColoredBox(
        color: C.bg,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
            child: Container(
              height: 64,
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: C.surface,
                borderRadius: BorderRadius.circular(34),
                border: Border.all(color: C.border),
                boxShadow: [BoxShadow(color: const Color(0xFF3B1A8C).withValues(alpha: .10), blurRadius: 22, offset: const Offset(0, 8))],
              ),
              child: LayoutBuilder(builder: (context, c) {
                final selW = c.maxWidth * .36;
                final otherW = (c.maxWidth - selW) / (_items.length - 1);
                return Row(children: [
                  for (var i = 0; i < _items.length; i++)
                    _NavButton(
                      item: _items[i],
                      selected: shell.currentIndex == i,
                      width: shell.currentIndex == i ? selW : otherW,
                      onTap: () => shell.goBranch(i, initialLocation: i == shell.currentIndex),
                    ),
                ]);
              }),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem {
  const _NavItem(this.label, this.icon, this.activeIcon);
  final String label;
  final PhosphorIconData icon;
  final PhosphorIconData activeIcon;
}

class _NavButton extends StatelessWidget {
  const _NavButton({required this.item, required this.selected, required this.width, required this.onTap});
  final _NavItem item;
  final bool selected;
  final double width;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      label: item.label,
      child: Pressable(
        onTap: onTap,
        haptic: true,
        scale: .94,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          width: width,
          height: 50,
          decoration: BoxDecoration(color: selected ? C.primary : Colors.transparent, borderRadius: BorderRadius.circular(26)),
          alignment: Alignment.center,
          child: ClipRect(
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              PhosphorIcon(selected ? item.activeIcon : item.icon, size: 23, color: selected ? Colors.white : const Color(0xFF8A85A3)),
              if (selected) ...[
                const SizedBox(width: 7),
                Flexible(child: Text(item.label, maxLines: 1, overflow: TextOverflow.clip, style: const TextStyle(fontFamily: T.family, fontSize: 13.5, fontWeight: FontWeight.w800, color: Colors.white))),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}
