import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';
import '../game/games.dart';
import '../i18n.dart';
import '../services/auth_service.dart';
import '../services/user_service.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Admin panel: faqat AuthService.isAdmin uchun. Foydalanuvchi qidirish va
/// tanga, yulduz, reyting, g'alaba/mag'lubiyat kabi qiymatlarni o'zgartirish.
/// Firestore rules ham faqat admin email'iga ruxsat beradi (firestore.rules).
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});
  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  final _q = TextEditingController();
  final _db = FirebaseFirestore.instance;
  List<DocumentSnapshot<Map<String, dynamic>>> items = [];
  bool loading = true;
  String title = 'So‘nggi foydalanuvchilar';
  String? error;

  @override
  void initState() {
    super.initState();
    _latest();
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _latest() async {
    setState(() {
      loading = true;
      error = null;
      title = 'So‘nggi foydalanuvchilar';
    });
    try {
      final s = await _db.collection('users').orderBy('created', descending: true).limit(40).get();
      items = s.docs;
    } catch (e) {
      error = 'Yuklab bo‘lmadi: $e';
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _search() async {
    var q = _q.text.trim();
    if (q.startsWith('@')) q = q.substring(1);
    if (q.isEmpty) return _latest();
    FocusScope.of(context).unfocus();
    setState(() {
      loading = true;
      error = null;
      title = 'Qidiruv natijasi';
    });
    final found = <String, DocumentSnapshot<Map<String, dynamic>>>{};
    Future<void> add(Future<QuerySnapshot<Map<String, dynamic>>> f) async {
      try {
        for (final d in (await f).docs) {
          found[d.id] = d;
        }
      } catch (_) {}
    }

    try {
      await Future.wait([
        add(_db.collection('users').where('username', isEqualTo: q.toLowerCase()).limit(5).get()),
        add(_db.collection('users').where('name', isEqualTo: q).limit(10).get()),
        if (int.tryParse(q) != null) add(_db.collection('users').where('pid', isEqualTo: int.parse(q)).limit(5).get()),
        if (q.length >= 20)
          () async {
            try {
              final d = await _db.collection('users').doc(q).get();
              if (d.exists) found[d.id] = d;
            } catch (_) {}
          }(),
      ]);
    } catch (_) {}
    items = found.values.toList();
    if (mounted) setState(() => loading = false);
  }

  Future<void> _open(String uid) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => _AdminUserEditor(uid: uid)));
    if (mounted) _search();
  }

  @override
  Widget build(BuildContext context) {
    final me = AuthService.user?.uid;
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.symmetric(horizontal: 16), children: [
          const TopBar('Admin panel'),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _q,
                onSubmitted: (_) => _search(),
                autocorrect: false,
                decoration: InputDecoration(
                  hintText: tr('Username, UID yoki ism'),
                  hintStyle: TextStyle(color: C.muted),
                  prefixIcon: Icon(Icons.search_rounded, color: C.muted),
                  filled: true,
                  fillColor: C.card,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: C.line)),
                  enabledBorder:
                      OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: C.line)),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(width: 90, child: WhiteButton('Izla', _search)),
          ]),
          const SizedBox(height: 10),
          if (me != null) DarkButton('O‘z hisobimni tahrirlash', () => _open(me), icon: Icons.manage_accounts_rounded),
          const SizedBox(height: 14),
          Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          if (loading)
            const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator()))
          else if (error != null)
            Padding(padding: const EdgeInsets.all(12), child: Text(error!, style: TextStyle(color: C.red)))
          else if (items.isEmpty)
            Padding(padding: const EdgeInsets.all(24), child: Center(child: Text('Hech narsa topilmadi', style: TextStyle(color: C.muted))))
          else
            for (final d in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AppCard(
                  padding: EdgeInsets.zero,
                  child: ListTile(
                    leading: Avatar((d.data()?['name'] ?? '?') as String, photo: d.data()?['photo'], size: 40),
                    title: Text('${d.data()?['name'] ?? 'Player'}', overflow: TextOverflow.ellipsis),
                    subtitle: Text(
                        '@${d.data()?['username'] ?? '-'}  •  UID ${d.data()?['pid'] ?? '-'}\n'
                        '🪙 ${d.data()?['coins'] ?? 0}   ⭐ ${d.data()?['stars'] ?? 0}   🏆 ${d.data()?[UserService.totalKey()] ?? 1200}',
                        style: TextStyle(color: C.muted, fontSize: 12.5)),
                    isThreeLine: true,
                    trailing: const Icon(Icons.edit_outlined, size: 20),
                    onTap: () => _open(d.id),
                  ),
                ),
              ),
          const SizedBox(height: 30),
        ]),
      ),
    );
  }
}

class _AdminUserEditor extends StatefulWidget {
  final String uid;
  const _AdminUserEditor({required this.uid});
  @override
  State<_AdminUserEditor> createState() => _AdminUserEditorState();
}

class _AdminUserEditorState extends State<_AdminUserEditor> {
  // (maydon kaliti, sarlavha)
  late final List<(String, String)> numeric = [
    ('coins', 'Tanga'),
    ('stars', 'Yulduz'),
    (UserService.totalKey(), 'Umumiy reyting'),
    for (final g in kAllGames) (UserService.ratingKey(g.id), '${g.name} reyting'),
    ('wins', 'G‘alabalar'),
    ('losses', 'Mag‘lubiyatlar'),
    ('draws', 'Duranglar'),
    ('games', 'O‘yinlar soni'),
  ];
  final Map<String, TextEditingController> ctl = {};
  final nameC = TextEditingController();
  Map<String, dynamic> orig = {};
  bool loading = true, saving = false;
  String? error;

  DocumentReference<Map<String, dynamic>> get ref => UserService.ref(widget.uid);

  @override
  void initState() {
    super.initState();
    for (final f in numeric) {
      ctl[f.$1] = TextEditingController();
    }
    _load();
  }

  @override
  void dispose() {
    for (final c in ctl.values) {
      c.dispose();
    }
    nameC.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final s = await ref.get();
      orig = s.data() ?? {};
      nameC.text = '${orig['name'] ?? ''}';
      for (final f in numeric) {
        final v = orig[f.$1];
        ctl[f.$1]!.text = v == null ? '' : '${(v as num).toInt()}';
      }
    } catch (e) {
      error = 'Yuklab bo‘lmadi: $e';
    }
    if (mounted) setState(() => loading = false);
  }

  void _bump(String key, int d) {
    final c = ctl[key]!;
    final v = int.tryParse(c.text.trim()) ?? 0;
    setState(() => c.text = '${(v + d) < 0 ? 0 : v + d}');
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    final upd = <String, dynamic>{};
    for (final f in numeric) {
      final t = ctl[f.$1]!.text.trim();
      if (t.isEmpty) continue;
      final v = int.tryParse(t);
      if (v == null) {
        toast(context, '${f.$2}: noto‘g‘ri son');
        return;
      }
      final old = orig[f.$1];
      if (old == null || (old as num).toInt() != v) upd[f.$1] = v;
    }
    final nm = nameC.text.trim();
    if (nm.isNotEmpty && nm != '${orig['name'] ?? ''}') upd['name'] = nm;
    if (upd.isEmpty) {
      toast(context, 'O‘zgarish yo‘q');
      return;
    }
    setState(() => saving = true);
    try {
      await ref.update(upd);
      orig = {...orig, ...upd};
      if (mounted) toast(context, 'Saqlandi: ${upd.keys.length} ta maydon');
    } catch (e) {
      if (mounted) toast(context, 'Saqlanmadi (rules e‘lon qilinganmi?): $e');
    }
    if (mounted) setState(() => saving = false);
  }

  Widget _field(String key, String label) {
    final quick = key == 'coins' || key == 'stars';
    final steps = key == 'coins' ? const [-1000, -100, 100, 1000] : const [-10, -1, 1, 10];
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        TextField(
          controller: ctl[key],
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            labelText: tr(label),
            filled: true,
            fillColor: C.card,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: C.line)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: C.line)),
          ),
        ),
        if (quick)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(spacing: 8, children: [
              for (final d in steps)
                ActionChip(
                  label: Text(d > 0 ? '+$d' : '$d'),
                  onPressed: () => _bump(key, d),
                ),
            ]),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(padding: const EdgeInsets.symmetric(horizontal: 16), children: [
                const TopBar('Foydalanuvchini tahrirlash'),
                if (error != null) Text(error!, style: TextStyle(color: C.red)),
                Text('@${orig['username'] ?? '-'}  •  UID ${orig['pid'] ?? '-'}',
                    style: TextStyle(color: C.gold, fontWeight: FontWeight.w600)),
                const SizedBox(height: 14),
                TextField(
                  controller: nameC,
                  decoration: InputDecoration(
                    labelText: tr('Ism'),
                    filled: true,
                    fillColor: C.card,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: C.line)),
                    enabledBorder:
                        OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: C.line)),
                  ),
                ),
                const SizedBox(height: 12),
                for (final f in numeric) _field(f.$1, f.$2),
                const SizedBox(height: 6),
                WhiteButton('Saqlash', saving ? null : _save, loading: saving),
                const SizedBox(height: 30),
              ]),
      ),
    );
  }
}
