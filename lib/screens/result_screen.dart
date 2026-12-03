import 'package:flutter/material.dart' hide Text;
import '../i18n.dart';
import '../services/user_service.dart';
import '../services/rank_service.dart';
import '../widgets/rank_widgets.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'game_screen.dart';
import 'lan_screen.dart';
import 'online_screen.dart';

class ResultScreen extends StatelessWidget {
  final String kind; // win | loss | draw
  final String title, sub, game, mode;
  final Reward? reward;
  final int level;
  final String? room;
  final int timeMs;
  final bool winnerTop; // faqat 'local' rejim: g'olib tepada o'tirgan o'yinchi bo'lsa, yozuv unga qarab aylantiriladi
  const ResultScreen({
    required this.kind,
    required this.title,
    required this.sub,
    required this.reward,
    required this.game,
    required this.mode,
    this.level = 1,
    this.room,
    this.timeMs = 300000,
    this.winnerTop = false,
  });

  @override
  Widget build(BuildContext context) {
    final win = kind == 'win';
    final col = win ? C.gold : (kind == 'draw' ? C.soft : C.red);
    final r = reward;
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -.5),
            radius: 1.0,
            colors: [col.withOpacity(.18), C.bg],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Column(children: [
              const Spacer(),
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: col.withOpacity(.35), blurRadius: 60, spreadRadius: 8)],
                ),
                child: Icon(
                  win ? Icons.emoji_events_rounded
                      : (kind == 'draw' ? Icons.handshake_rounded : Icons.sentiment_dissatisfied_rounded),
                  size: 150, color: col),
              ),
              const SizedBox(height: 14),
              RotatedBox(
                quarterTurns: winnerTop ? 2 : 0,
                child: Text(title, textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 38, fontWeight: FontWeight.w800, color: col)),
              ),
              const SizedBox(height: 4),
              Text(sub, style: TextStyle(color: C.muted)),
              const SizedBox(height: 22),
              if (r != null && (r.coins > 0 || r.stars > 0))
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.monetization_on_rounded, color: C.gold, size: 30),
                  const SizedBox(width: 6),
                  Text('+${r.coins}', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
                  const SizedBox(width: 28),
                  Icon(Icons.star_rounded, color: C.gold, size: 32),
                  const SizedBox(width: 6),
                  Text('+${r.stars}', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
                ]),
              if (r != null && r.stars > 0) ...[
                const SizedBox(height: 14),
                Row(children: [
                  RankChip(RankService.of(r.newStars)),
                  const SizedBox(width: 12),
                  Expanded(child: RankProgress(r.newStars)),
                ]),
              ],
              if (r?.rankUp != null) _RankUpTrigger(r!.rankUp!, r.rankBonus),
              const SizedBox(height: 18),
              if (r != null && mode == 'online')
                AppCard(
                  padding: const EdgeInsets.all(16),
                  child: Row(children: [
                    const Crown(size: 40),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Reyting ${r.delta >= 0 ? '+' : ''}${r.delta}',
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                        Text('Siz hozir: ${r.newRating}', style: TextStyle(color: C.muted)),
                      ]),
                    ),
                    Icon(r.delta >= 0 ? Icons.trending_up_rounded : Icons.trending_down_rounded,
                        color: r.delta >= 0 ? C.green : C.red),
                  ]),
                ),
              const Spacer(),
              WhiteButton('Yana o\u2018ynash', () {
                if (mode == 'online') {
                  Navigator.popUntil(context, (r) => r.isFirst);
                  Navigator.push(context, MaterialPageRoute(builder: (_) => OnlineScreen(game: game)));
                } else if (mode == 'lan') {
                  Navigator.popUntil(context, (r) => r.isFirst);
                  Navigator.push(context, MaterialPageRoute(builder: (_) => LanScreen(game: game)));
                } else {
                  Navigator.pushReplacement(context, MaterialPageRoute(
                      builder: (_) => GameScreen(game: game, mode: mode, level: level, timeMs: timeMs)));
                }
              }),
              const SizedBox(height: 10),
              DarkButton('Bosh sahifa', () => Navigator.popUntil(context, (r) => r.isFirst)),
              const SizedBox(height: 16),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Ekran ochilgach "Yangi daraja!" oynasini bir marta ko'rsatadi (o'zi ko'rinmaydi).
class _RankUpTrigger extends StatefulWidget {
  final Rank rank;
  final int bonus;
  const _RankUpTrigger(this.rank, this.bonus);
  @override
  State<_RankUpTrigger> createState() => _RankUpTriggerState();
}

class _RankUpTriggerState extends State<_RankUpTrigger> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await Future.delayed(const Duration(milliseconds: 500));
      if (mounted) showRankUp(context, widget.rank, widget.bonus);
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
