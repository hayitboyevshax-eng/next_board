import 'package:flutter/material.dart' hide Text;
import 'package:flutter/widgets.dart' as w show Text;
import '../data/countries.dart';
import '../i18n.dart';
import '../screens/clan_screen.dart';
import '../services/clan_service.dart';
import '../theme.dart';
import 'common.dart';

/// Davlat bayrog'i (emoji) doira ichida
class FlagCircle extends StatelessWidget {
  final String? code;
  final double size;
  const FlagCircle(this.code, {this.size = 24, super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: C.card,
        border: Border.all(color: C.line, width: 1),
      ),
      child: w.Text(flagOf(code), style: TextStyle(fontSize: size * .58, height: 1.1)),
    );
  }
}

/// Ilova ichida tayyorlangan clan emblemalari (galereyadan rasm yuklash yo'q —
/// shuning uchun noqulay/nomaqbul tasvir qo'yib bo'lmaydi).
class ClanEmblems {
  static const List<(IconData, Color, Color)> all = [
    (Icons.shield_rounded, Color(0xFFD4A537), Color(0xFF3B2F12)),
    (Icons.castle_rounded, Color(0xFF8E9AAF), Color(0xFF232A36)),
    (Icons.bolt_rounded, Color(0xFFFACC15), Color(0xFF3A3108)),
    (Icons.local_fire_department_rounded, Color(0xFFFB923C), Color(0xFF3B1D0B)),
    (Icons.star_rounded, Color(0xFFFFD166), Color(0xFF3A2D0C)),
    (Icons.diamond_rounded, Color(0xFF38BDF8), Color(0xFF0C2C3B)),
    (Icons.rocket_launch_rounded, Color(0xFFA78BFA), Color(0xFF241A45)),
    (Icons.emoji_events_rounded, Color(0xFFF59E0B), Color(0xFF3A2606)),
    (Icons.military_tech_rounded, Color(0xFF34D399), Color(0xFF0B3325)),
    (Icons.psychology_rounded, Color(0xFFF472B6), Color(0xFF3A1226)),
    (Icons.public_rounded, Color(0xFF60A5FA), Color(0xFF10264A)),
    (Icons.auto_awesome_rounded, Color(0xFFFDE68A), Color(0xFF33290F)),
  ];
  static int get count => all.length;
  static int clamp(int? i) => (i == null || i < 0 || i >= all.length) ? 0 : i;
}

/// Clan emblemasi (tayyor ro'yxatdan). [flag] berilsa pastki burchakda bayroq chiqadi.
class ClanPhoto extends StatelessWidget {
  final int? emblem;
  final double size;
  final String? flag;
  const ClanPhoto({
    this.emblem,
    this.size = 48,
    this.flag,
    super.key,
  });

  Widget _ring(Widget child) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: C.gold.withOpacity(.6), width: size > 80 ? 2.5 : 1.5),
        ),
        child: ClipOval(child: child),
      );

  @override
  Widget build(BuildContext context) {
    final e = ClanEmblems.all[ClanEmblems.clamp(emblem)];
    final body = _ring(Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [e.$3, Color.lerp(e.$3, e.$2, .25)!],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Icon(e.$1, size: size * .55, color: e.$2),
    ));
    if (flag == null) return SizedBox(width: size, height: size, child: body);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(child: body),
        Positioned(
          right: -size * .06,
          bottom: -size * .06,
          child: FlagCircle(flag, size: size * .38),
        ),
      ]),
    );
  }
}

/// "Title" ko'rinishidagi belgi: [bayroq + clan nomi]
class ClanChip extends StatelessWidget {
  final String name;
  final String? flag;
  final double maxNameWidth;
  final bool showFlag;
  const ClanChip(this.name, this.flag, {this.maxNameWidth = 96, this.showFlag = true, super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: C.gold.withOpacity(.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: C.gold.withOpacity(.4), width: 1),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (showFlag) ...[
          w.Text(flagOf(flag), style: const TextStyle(fontSize: 12, height: 1.15)),
          const SizedBox(width: 4),
        ],
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxNameWidth),
          child: w.Text(name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 11,
                  height: 1.2,
                  fontWeight: FontWeight.w800,
                  color: C.gold,
                  letterSpacing: .2)),
        ),
      ]),
    );
  }
}

/// O'yinchi ismi yonida clan belgisi. [clanId] — foydalanuvchi hujjatidagi 'clanId' (null bo'lsa hech narsa chiqmaydi).
class ClanTag extends StatelessWidget {
  final Object? clanId;
  final Object? tag; // foydalanuvchining shaxsiy TAG'i (users/{uid}.clanTag); bo'lsa clan nomi o'rniga chiqadi
  final bool tappable;
  final double maxNameWidth;
  const ClanTag(this.clanId,
      {this.tag, this.tappable = true, this.maxNameWidth = 96, super.key});

  @override
  Widget build(BuildContext context) {
    final raw = clanId;
    final id = (raw is String && raw.isNotEmpty) ? raw : null;
    if (id == null) return const SizedBox.shrink();
    return ValueListenableBuilder<int>(
      valueListenable: ClanService.tick,
      builder: (_, __, ___) => FutureBuilder<Map<String, dynamic>?>(
        future: ClanService.lite(id),
        initialData: ClanService.liteSync(id),
        builder: (context, s) {
          final d = s.data;
          if (d == null) return const SizedBox.shrink();
          final t = (tag is String && (tag as String).trim().isNotEmpty) ? (tag as String).trim() : null;
          final chip = ClanChip(t ?? '${d['name'] ?? ''}', d['flag'] as String?,
              maxNameWidth: maxNameWidth);
          if (!tappable) return chip;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => openClan(context, id),
            child: chip,
          );
        },
      ),
    );
  }
}

/// Profildagi clan kartasi: clani bo'lsa — clan ma'lumoti, bo'lmasa — qo'shilish/yaratish taklifi
class ClanEntryCard extends StatelessWidget {
  final Object? clanId;
  final bool showEmpty;
  const ClanEntryCard({this.clanId, this.showEmpty = true, super.key});

  @override
  Widget build(BuildContext context) {
    final raw = clanId;
    final id = (raw is String && raw.isNotEmpty) ? raw : null;
    if (id == null) {
      if (!showEmpty) return const SizedBox.shrink();
      return AppCard(
        onTap: () => openClans(context),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(children: [
          ClanPhoto(size: 48),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Clan', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              const SizedBox(height: 2),
              Text('Clanga qo‘shiling yoki o‘zingizniki yarating',
                  style: TextStyle(color: C.muted, fontSize: 12.5)),
            ]),
          ),
          Icon(Icons.chevron_right_rounded, color: C.muted),
        ]),
      );
    }
    return ValueListenableBuilder<int>(
      valueListenable: ClanService.tick,
      builder: (_, __, ___) => FutureBuilder<Map<String, dynamic>?>(
        future: ClanService.lite(id),
        initialData: ClanService.liteSync(id),
        builder: (context, s) {
          final d = s.data;
          if (d == null) return const SizedBox.shrink();
          final cnt = (d['count'] as num?)?.toInt() ?? 0;
          return AppCard(
            onTap: () => openClan(context, id),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(children: [
              ClanPhoto(emblem: (d['emblem'] as num?)?.toInt(), size: 48, flag: d['flag'] as String?),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Clan', style: TextStyle(color: C.muted, fontSize: 11.5)),
                  w.Text('${d['name'] ?? ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  Text('$cnt / ${ClanService.maxMembers} a‘zo',
                      style: TextStyle(color: C.gold, fontSize: 12.5, fontWeight: FontWeight.w600)),
                ]),
              ),
              Icon(Icons.chevron_right_rounded, color: C.muted),
            ]),
          );
        },
      ),
    );
  }
}
