import 'package:flutter/material.dart';
import '../theme.dart';
import 'common.dart';

class VsPlayer {
  final String name, username;
  final int? rating;
  final String? photo;
  final bool white;
  const VsPlayer({required this.name, this.username = '', this.rating, this.photo, required this.white});
}

/// "VS" ko'rinishi: yuqorida bitta o'yinchi, pastda ikkinchisi, o'rtada VS belgisi.
class VsView extends StatelessWidget {
  final VsPlayer top, bottom;
  const VsView({super.key, required this.top, required this.bottom});

  Widget _slide(double dx, Widget child) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 1.0, end: 0.0),
        duration: const Duration(milliseconds: 550),
        curve: Curves.easeOutCubic,
        child: child,
        builder: (context, v, ch) => Opacity(
          opacity: (1 - v).clamp(0.0, 1.0).toDouble(),
          child: Transform.translate(offset: Offset(dx * v, 0), child: ch),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, cons) {
      final w = cons.maxWidth;
      return Stack(children: [
        Column(children: [
          Expanded(child: _slide(-w, _Panel(p: top, bottomSide: false))),
          Expanded(child: _slide(w, _Panel(p: bottom, bottomSide: true))),
        ]),
        Positioned.fill(
          child: Center(
            child: Stack(alignment: Alignment.center, children: [
              Container(
                height: 2,
                margin: const EdgeInsets.symmetric(horizontal: 12),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0x00FFC53D), Color(0xFFFFC53D), Color(0x00FFC53D)],
                  ),
                ),
              ),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.0, end: 1.0),
                duration: const Duration(milliseconds: 800),
                curve: Curves.elasticOut,
                builder: (context, v, child) => Transform.scale(scale: v, child: child),
                child: Container(
                  width: 78,
                  height: 78,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      colors: [Color(0xFFFFE08A), Color(0xFFFFA800)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    border: Border.all(color: Colors.black, width: 4),
                    boxShadow: const [BoxShadow(color: Color(0x99FFC53D), blurRadius: 26, spreadRadius: 2)],
                  ),
                  child: const Text('VS',
                      style: TextStyle(
                        color: Colors.black,
                        fontSize: 29,
                        fontWeight: FontWeight.w900,
                        fontStyle: FontStyle.italic,
                      )),
                ),
              ),
            ]),
          ),
        ),
      ]);
    });
  }
}

class _Panel extends StatelessWidget {
  final VsPlayer p;
  final bool bottomSide;
  const _Panel({required this.p, required this.bottomSide});

  @override
  Widget build(BuildContext context) {
    final accent = p.white ? Colors.white : C.gold;
    final details = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: bottomSide ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Text(p.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        if (p.username.isNotEmpty)
          Text('@${p.username}', style: const TextStyle(color: C.muted, fontSize: 13)),
        const SizedBox(height: 8),
        Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.emoji_events_rounded, size: 18, color: C.gold),
          const SizedBox(width: 4),
          Text(p.rating == null ? '\u2014' : '${p.rating}',
              style: const TextStyle(color: C.gold, fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 6),
        Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: p.white ? Colors.white : const Color(0xFF0B0B0C),
              border: Border.all(color: p.white ? Colors.black54 : Colors.white70, width: 1.2),
            ),
          ),
          const SizedBox(width: 6),
          Text(p.white ? 'Oq donalar' : 'Qora donalar',
              style: const TextStyle(color: Colors.white70, fontSize: 12)),
        ]),
      ],
    );
    final avatar = Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: accent, width: 2),
        boxShadow: [BoxShadow(color: accent.withOpacity(.25), blurRadius: 18)],
      ),
      child: Avatar(p.name, photo: p.photo, size: 88),
    );
    final row = <Widget>[avatar, const SizedBox(width: 16), Expanded(child: details)];
    return Container(
      margin: EdgeInsets.fromLTRB(16, bottomSide ? 44 : 6, 16, bottomSide ? 6 : 44),
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: accent.withOpacity(.35)),
        gradient: LinearGradient(
          colors: [accent.withOpacity(.14), const Color(0xFF121214)],
          begin: bottomSide ? Alignment.centerRight : Alignment.centerLeft,
          end: bottomSide ? Alignment.centerLeft : Alignment.centerRight,
        ),
      ),
      child: Row(children: bottomSide ? row.reversed.toList() : row),
    );
  }
}
