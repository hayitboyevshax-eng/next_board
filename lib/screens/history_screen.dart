import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart' hide Text;
import '../i18n.dart';
import '../game/games.dart';
import '../services/auth_service.dart';
import '../theme.dart';
import '../widgets/common.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen();
  @override
  Widget build(BuildContext context) {
    final uid = AuthService.user!.uid;
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          const TopBar('O\u2018yin tarixi'),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('users').doc(uid).collection('history')
                  .orderBy('created', descending: true).limit(40).snapshots(),
              builder: (c, s) {
                if (!s.hasData) return Center(child: CircularProgressIndicator(color: C.ink));
                final docs = s.data!.docs;
                if (docs.isEmpty) {
                  return Center(child: Text('Hali o\u2018yinlar yo\u2018q', style: TextStyle(color: C.muted)));
                }
                return ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: docs.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (c, i) {
                    final d = docs[i].data();
                    final r = d['result'];
                    final col = r == 'win' ? C.green : (r == 'loss' ? C.red : C.soft);
                    final txt = r == 'win' ? 'G\u2018alaba' : (r == 'loss' ? 'Mag\u2018lubiyat' : 'Durang');
                    final dt = DateTime.fromMillisecondsSinceEpoch(d['created'] ?? 0);
                    final delta = (d['delta'] ?? 0) as int;
                    return AppCard(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      child: Row(children: [
                        Container(width: 6, height: 38,
                            decoration: BoxDecoration(color: col, borderRadius: BorderRadius.circular(3))),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('$txt  \u2022  ${gameName('${d['game']}')}',
                                style: const TextStyle(fontWeight: FontWeight.w700)),
                            Text('${d['opp'] ?? ''}  \u2022  ${dt.day.toString().padLeft(2, '0')}.${dt.month.toString().padLeft(2, '0')}.${dt.year}',
                                style: TextStyle(color: C.muted, fontSize: 12)),
                          ]),
                        ),
                        if (delta != 0)
                          Text('${delta > 0 ? '+' : ''}$delta',
                              style: TextStyle(color: delta > 0 ? C.green : C.red, fontWeight: FontWeight.w800)),
                      ]),
                    );
                  },
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}
