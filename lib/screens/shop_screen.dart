import 'package:flutter/material.dart' hide Text;
import '../i18n.dart';
import '../services/auth_service.dart';
import '../services/shop_service.dart';
import '../services/user_service.dart';
import '../theme.dart';
import '../widgets/common.dart';

class ShopScreen extends StatefulWidget {
  const ShopScreen();
  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  static const _tabs = [
    ['pieces', 'Donalar'],
    ['frame', 'Ramka'],
    ['name', 'Ism rangi'],
  ];
  int tab = 0;
  String? busy;
  String get uid => AuthService.user!.uid;

  Future<void> _tap(ShopItem it, Map<String, dynamic>? d) async {
    if (busy != null) return;
    final has = ShopService.owned(d).contains(it.id);
    setState(() => busy = it.id);
    try {
      if (has) {
        await ShopService.equip(uid, it);
      } else {
        final err = await ShopService.buy(uid, it);
        if (mounted) toast(context, err ?? '${it.name} sotib olindi va tanlandi');
      }
    } catch (e) {
      if (mounted) toast(context, AuthService.errorText(e));
    }
    if (mounted) setState(() => busy = null);
  }

  Widget _preview(ShopItem it, String shownName) {
    switch (it.cat) {
      case 'pieces':
        final w = it.c1 ?? Colors.white;
        final b = it.c2 ?? const Color(0xFF111111);
        Widget sq(Color bg, Color fg, bool white) => Expanded(
              child: Container(
                color: bg,
                alignment: Alignment.center,
                child: Text('♞︎',
                    style: TextStyle(
                      fontSize: 44,
                      height: 1,
                      color: fg,
                      shadows: white
                          ? const [Shadow(color: Colors.black, blurRadius: 2)]
                          : const [Shadow(color: Colors.white54, blurRadius: 1.5)],
                    )),
              ),
            );
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            height: 78,
            child: Row(children: [
              sq(const Color(0xFFE4E3CB), w, true),
              sq(const Color(0xFF769656), b, false),
            ]),
          ),
        );
      case 'frame':
        return SizedBox(
          height: 78,
          child: Center(child: Avatar(shownName, size: 66, frame: it.id)),
        );
      default:
        return SizedBox(
          height: 78,
          child: Center(
            child: Text(shownName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: it.c1 ?? C.ink)),
          ),
        );
    }
  }

  Widget _card(ShopItem it, Map<String, dynamic>? d, int coins, String shownName) {
    final has = ShopService.owned(d).contains(it.id);
    final on = ShopService.equippedIn(d, it.cat) == it.id;
    final loading = busy == it.id;
    final locked = !has && coins < it.price;
    Widget label;
    if (on) {
      label = const Text('Tanlangan', style: TextStyle(fontWeight: FontWeight.w700));
    } else if (has) {
      label = const Text('Tanlash', style: TextStyle(fontWeight: FontWeight.w700));
    } else {
      label = Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(Icons.monetization_on_rounded, size: 18, color: C.gold),
        const SizedBox(width: 5),
        Text('${it.price}', style: const TextStyle(fontWeight: FontWeight.w800)),
      ]);
    }
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: C.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: on ? C.gold : C.line, width: on ? 1.5 : 1),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _preview(it, shownName),
        const SizedBox(height: 10),
        Text(it.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const Spacer(),
        SizedBox(
          height: 40,
          child: OutlinedButton(
            onPressed: (on || loading) ? null : () => _tap(it, d),
            style: OutlinedButton.styleFrom(
              foregroundColor: locked ? C.muted : C.ink,
              side: BorderSide(color: locked ? C.line : C.muted.withOpacity(.6)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: loading
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : label,
          ),
        ),
      ]),
    );
  }

  Widget _tabBar() => Row(children: [
        for (int i = 0; i < _tabs.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() => tab = i),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: tab == i ? C.ink : C.card,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: tab == i ? C.ink : C.line),
                ),
                child: Text(_tabs[i][1],
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                        color: tab == i ? C.bg : C.ink)),
              ),
            ),
          ),
        ],
      ]);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: StreamBuilder<Map<String, dynamic>?>(
          stream: UserService.watch(uid),
          builder: (context, snap) {
            final d = snap.data;
            final coins = (d?['coins'] as num?)?.toInt() ?? 0;
            final shown = ((d?['name'] as String?) ?? 'Shahzod');
            final cat = _tabs[tab][0];
            final list = [for (final it in ShopService.items) if (it.cat == cat) it];
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const TopBar('Do‘kon', back: false),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: C.card,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: C.line),
                  ),
                  child: Row(children: [
                    Icon(Icons.monetization_on_rounded, color: C.gold, size: 28),
                    const SizedBox(width: 10),
                    Text('$coins', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('tanga — o‘yin yutib toping',
                          style: TextStyle(color: C.muted, fontSize: 13)),
                    ),
                  ]),
                ),
                const SizedBox(height: 14),
                _tabBar(),
                const SizedBox(height: 14),
                Expanded(
                  child: snap.connectionState == ConnectionState.waiting && d == null
                      ? const Center(child: CircularProgressIndicator())
                      : GridView.count(
                          crossAxisCount: 2,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                          childAspectRatio: .86,
                          padding: const EdgeInsets.only(bottom: 16),
                          children: [for (final it in list) _card(it, d, coins, shown)],
                        ),
                ),
              ]),
            );
          },
        ),
      ),
    );
  }
}
