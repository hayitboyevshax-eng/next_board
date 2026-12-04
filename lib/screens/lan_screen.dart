import 'dart:math';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart' hide Text;
import '../i18n.dart';
import 'package:flutter/services.dart';
import '../game/games.dart';
import '../services/lan_service.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'billiard_screen.dart';
import 'game_screen.dart';

/// Hotspot orqali o'ynash: bitta telefon hotspot yoqadi va xona ochadi,
/// ikkinchisi shu hotspotga ulanib xonaga qo'shiladi.
class LanScreen extends StatefulWidget {
  final String game;
  const LanScreen({required this.game});
  @override
  State<LanScreen> createState() => _LanScreenState();
}

class _LanScreenState extends State<LanScreen> {
  bool hostTab = true;
  int colorChoice = 0; // 0 oq, 1 qora, 2 tasodifiy
  int timeMs = 300000;

  // host
  LanHost? host;
  bool hosting = false;
  List<String> myIps = [];
  bool ipsReady = false;

  // client
  final ip = TextEditingController();
  final List<LanPeer> found = [];
  bool scanning = false;
  bool busy = false;
  int _scanId = 0;
  bool handedOver = false;

  String get myName {
    final n = FirebaseAuth.instance.currentUser?.displayName;
    return (n == null || n.trim().isEmpty) ? 'O‘yinchi' : n.trim();
  }

  String get gameLabel => gameName(widget.game);
  GameInfo get ginfo => gameInfo(widget.game);
  bool get isBilliard => widget.game == 'billiard';

  @override
  void dispose() {
    _scanId++;
    ip.dispose();
    if (!handedOver) {
      host?.stop();
    }
    super.dispose();
  }

  // ---------------- host ----------------
  Future<void> _startHost() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final white = isBilliard ? true : (colorChoice == 0 ? true : (colorChoice == 1 ? false : Random().nextBool()));
      final h = LanHost(
        game: widget.game,
        name: myName,
        hostWhite: white,
        timeMs: timeMs,
        onJoined: (conn, peerName) {
          if (!mounted) {
            conn.close();
            return;
          }
          handedOver = true;
          host?.stop(keepPlayer: true);
          HapticFeedback.mediumImpact();
          Navigator.pushReplacement(context, MaterialPageRoute(
              builder: (_) => isBilliard
                  ? BilliardScreen(mode: 'lan', lan: conn, lanHost: true, oppName: peerName)
                  : GameScreen(
                      game: widget.game,
                      mode: 'lan',
                      lan: conn,
                      lanWhite: white,
                      lanOppName: peerName,
                      timeMs: timeMs,
                    )));
        },
      );
      await h.start();
      if (!mounted) {
        h.stop();
        return;
      }
      setState(() {
        host = h;
        hosting = true;
        myIps = [];
        ipsReady = false;
      });
      // IP manzillar alohida aniqlanadi — ekran kutib qolmaydi
      LanNet.localIps().timeout(const Duration(seconds: 3), onTimeout: () => <String>[]).then((ips) {
        if (mounted) setState(() { myIps = ips; ipsReady = true; });
      });
    } catch (e) {
      if (mounted) toast(context, e is String ? e : 'Xatolik: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _stopHost() async {
    await host?.stop();
    if (mounted) setState(() { host = null; hosting = false; });
  }

  // ---------------- client ----------------
  Future<void> _scan() async {
    final id = ++_scanId;
    setState(() { scanning = true; found.clear(); });
    await LanNet.scan((p) {
      if (!mounted || id != _scanId) return;
      if (found.any((x) => x.ip == p.ip)) return;
      setState(() => found.add(p));
    }, cancelled: () => !mounted || id != _scanId);
    if (mounted && id == _scanId) setState(() => scanning = false);
  }

  Future<void> _connect(String addr) async {
    if (busy) return;
    addr = addr.trim();
    if (!RegExp(r'^\d{1,3}(\.\d{1,3}){3}$').hasMatch(addr)) {
      toast(context, 'IP manzilni to‘g‘ri kiriting (masalan 192.168.43.1)');
      return;
    }
    setState(() => busy = true);
    try {
      final (conn, hostName, hostWhite, game, hostTime) = await LanNet.join(addr, myName);
      if (!mounted) {
        conn.close();
        return;
      }
      handedOver = true;
      _scanId++;
      Navigator.pushReplacement(context, MaterialPageRoute(
          builder: (_) => game == 'billiard'
              ? BilliardScreen(mode: 'lan', lan: conn, lanHost: false, oppName: hostName)
              : GameScreen(
                  game: game,
                  mode: 'lan',
                  lan: conn,
                  lanWhite: !hostWhite,
                  lanOppName: hostName,
                  timeMs: hostTime,
                )));
    } catch (e) {
      if (mounted) toast(context, e is String ? e : 'Xatolik: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  // ---------------- UI ----------------
  Widget _tab(String t, IconData ic, bool on, VoidCallback tap) => Expanded(
        child: GestureDetector(
          onTap: tap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            height: 46,
            decoration: BoxDecoration(
              color: on ? C.ink : C.card2,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: C.line),
            ),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(ic, size: 20, color: on ? C.onInk : C.soft),
              const SizedBox(width: 8),
              Text(t, style: TextStyle(fontWeight: FontWeight.w700, color: on ? C.onInk : C.ink)),
            ]),
          ),
        ),
      );

  Widget _step(int n, String t) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 22, height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: C.card2, shape: BoxShape.circle),
            child: Text('$n', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(t, style: TextStyle(color: C.muted, fontSize: 13.5, height: 1.3))),
        ]),
      );

  Widget _hint(IconData ic, String t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: C.card2,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: C.line),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(ic, size: 19, color: C.soft),
          const SizedBox(width: 10),
          Expanded(child: Text(t, style: TextStyle(color: C.muted, fontSize: 13, height: 1.3))),
        ]),
      );

  Widget _hostView() {
    if (hosting) {
      return Column(children: [
        AppCard(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              SizedBox(width: 20, height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.5, color: C.ink)),
              const SizedBox(width: 12),
              const Text('Raqib kutilmoqda...', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            ]),
            const SizedBox(height: 4),
            Text(isBilliard
                    ? '$gameLabel  •  9 shar'
                    : '$gameLabel  •  siz ${(host!.hostWhite ? ginfo.firstName : ginfo.secondName).toLowerCase()} tomonda  •  ${TimeChips.label(timeMs)}',
                style: TextStyle(color: C.muted, fontSize: 13)),
            const SizedBox(height: 14),
            Text('Sizning IP manzilingiz', style: TextStyle(color: C.muted, fontSize: 13)),
            const SizedBox(height: 8),
            if (!ipsReady)
              Text('Aniqlanmoqda...', style: TextStyle(color: C.muted))
            else if (myIps.isEmpty)
              Text('Topilmadi — hotspot yoqilganini tekshiring',
                  textAlign: TextAlign.center, style: TextStyle(color: C.red))
            else
              for (final a in myIps)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: GestureDetector(
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: a));
                      toast(context, 'IP nusxalandi');
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                      decoration: BoxDecoration(
                        color: C.card2, borderRadius: BorderRadius.circular(16), border: Border.all(color: C.line)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text(a, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: 1)),
                        const SizedBox(width: 10),
                        Icon(Icons.copy_rounded, color: C.muted, size: 20),
                      ]),
                    ),
                  ),
                ),
          ]),
        ),
        const SizedBox(height: 14),
        AppCard(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Do‘stingiz nima qiladi?', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            _step(1, 'Hotspotingizga Wi-Fi orqali ulanadi'),
            _step(2, 'Hotspot → Qo‘shilish: xonangiz o‘zi chiqadi (yoki IP ni kiritadi)'),
          ]),
        ),
        const SizedBox(height: 14),
        DarkButton('Bekor qilish', _stopHost),
      ]);
    }
    return Column(children: [
      _hint(Icons.wifi_tethering_rounded,
          'Avval telefoningizda Hotspotni yoqing, keyin xona oching. Internet shart emas.'),
      const SizedBox(height: 12),
      AppCard(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Text('$gameLabel — xona ochish', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          ),
          if (!isBilliard) ...[
          const SizedBox(height: 14),
          const Align(
            alignment: Alignment.centerLeft,
            child: Text('Siz qaysi tomondan o‘ynaysiz?', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 8),
          Row(children: [
            for (int i = 0; i < 3; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => colorChoice = i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: colorChoice == i ? C.ink : C.card2,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: C.line),
                    ),
                    child: Text([ginfo.firstName, ginfo.secondName, 'Tasodifiy'][i],
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: colorChoice == i ? C.onInk : C.ink)),
                  ),
                ),
              ),
            ],
          ]),
          const SizedBox(height: 14),
          const Align(
            alignment: Alignment.centerLeft,
            child: Text('Vaqt', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 8),
          TimeChips(value: timeMs, onChanged: (v) => setState(() => timeMs = v)),
          ],
          const SizedBox(height: 16),
          WhiteButton('Xonani ochish', _startHost,
              loading: busy, icon: const Icon(Icons.play_arrow_rounded)),
        ]),
      ),
    ]);
  }

  Widget _peerTile(LanPeer p) {
    final g = gameName(p.game);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        onTap: (busy || p.busy) ? null : () => _connect(p.ip),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(children: [
          Avatar(p.name, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              Text('$g  •  ${p.ip}${p.busy ? '  •  band' : ''}',
                  style: TextStyle(color: C.muted, fontSize: 12.5)),
            ]),
          ),
          Icon(p.busy ? Icons.lock_outline_rounded : Icons.chevron_right_rounded, size: 26),
        ]),
      ),
    );
  }

  Widget _joinView() {
    return Column(children: [
      _hint(Icons.wifi_rounded,
          'Do‘stingiz hotspotiga Wi-Fi orqali ulaning, so‘ng quyidan uning xonasini tanlang.'),
      const SizedBox(height: 12),
      AppCard(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(
              child: Text('Topilgan xonalar', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            ),
            if (scanning)
              SizedBox(width: 18, height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: C.ink))
            else
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: _scan,
                icon: const Icon(Icons.refresh_rounded),
              ),
          ]),
          const SizedBox(height: 8),
          if (found.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Center(
                child: Text(
                  scanning ? 'Qidirilmoqda...' : 'Xona topilmadi. Hotspotga ulanganingizni tekshiring.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: C.muted, fontSize: 13),
                ),
              ),
            )
          else
            for (final p in found) _peerTile(p),
        ]),
      ),
      const SizedBox(height: 12),
      AppCard(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Yoki IP orqali ulaning', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: Container(
                height: 50,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: C.card2, borderRadius: BorderRadius.circular(14), border: Border.all(color: C.line)),
                child: Row(children: [
                  Icon(Icons.lan_outlined, color: C.muted, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: ip,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                      style: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: 1),
                      decoration: InputDecoration(
                        hintText: '192.168.43.1',
                        hintStyle: TextStyle(color: C.muted, fontWeight: FontWeight.w400),
                        border: InputBorder.none,
                        isDense: true,
                      ),
                      onSubmitted: _connect,
                    ),
                  ),
                ]),
              ),
            ),
            const SizedBox(width: 10),
            GestureDetector(
              onTap: busy ? null : () => _connect(ip.text),
              child: Container(
                height: 50,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: C.ink, borderRadius: BorderRadius.circular(14)),
                child: busy
                    ? SizedBox(width: 20, height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2.5, color: C.onInk))
                    : Text('Ulanish',
                        style: TextStyle(color: C.onInk, fontWeight: FontWeight.w800, fontSize: 15)),
              ),
            ),
          ]),
        ]),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: true,
      child: Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Column(children: [
              const TopBar('Hotspot o‘yin'),
              const SizedBox(height: 6),
              Row(children: [
                _tab('Xona ochish', Icons.wifi_tethering_rounded, hostTab, () {
                  if (hostTab) return;
                  _scanId++;
                  setState(() { hostTab = true; scanning = false; });
                }),
                const SizedBox(width: 10),
                _tab('Qo‘shilish', Icons.login_rounded, !hostTab, () {
                  if (!hostTab) return;
                  if (hosting) { toast(context, 'Avval xonani bekor qiling'); return; }
                  setState(() => hostTab = false);
                  _scan();
                }),
              ]),
              const SizedBox(height: 14),
              hostTab ? _hostView() : _joinView(),
              const SizedBox(height: 16),
            ]),
          ),
        ),
      ),
    );
  }
}
