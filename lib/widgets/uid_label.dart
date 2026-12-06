import 'package:flutter/material.dart' hide Text;
import 'package:flutter/widgets.dart' as w show Text;
import '../i18n.dart';
import '../theme.dart';

/// UID ko'rinishi. Oddiy foydalanuvchida sodda matn; admin uchun oltin, yaltiroq nishon.
class UidLabel extends StatelessWidget {
  final Object? pid;
  final bool admin;
  final bool guest;
  const UidLabel(this.pid, {this.admin = false, this.guest = false, super.key});

  @override
  Widget build(BuildContext context) {
    if (!admin) {
      return Text(guest ? 'Mehmon  \u2022  UID: ${pid ?? ''}' : 'UID: ${pid ?? ''}',
          style: TextStyle(color: C.muted, fontSize: 18, letterSpacing: .5));
    }
    const g1 = Color(0xFFFFE08A), g2 = Color(0xFFE2B454), g3 = Color(0xFF9C6B1E);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 16, 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        gradient: const LinearGradient(colors: [Color(0xFF2A1F08), Color(0xFF4A3510), Color(0xFF2A1F08)]),
        border: Border.all(color: g2, width: 1.6),
        boxShadow: [BoxShadow(color: g2.withOpacity(.35), blurRadius: 18, spreadRadius: 1)],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.verified_rounded, color: g1, size: 22),
        const SizedBox(width: 8),
        ShaderMask(
          shaderCallback: (r) => const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [g1, g2, g3],
          ).createShader(r),
          child: w.Text('UID  ${pid ?? ''}',
              style: const TextStyle(
                  color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: 2.5)),
        ),
        const SizedBox(width: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(color: g2, borderRadius: BorderRadius.circular(8)),
          child: const w.Text('ADMIN',
              style: TextStyle(color: Color(0xFF2A1F08), fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1)),
        ),
      ]),
    );
  }
}
