import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/friends_service.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'challenge_wait_screen.dart';

/// O'yin turini tanlatadi, chaqiriq yuboradi va VS kutish ekranini ochadi.
Future<void> startChallenge(BuildContext context, String friendUid) async {
  final game = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: C.card,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (c) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const SizedBox(height: 16),
        const Text('Qaysi o\u2018yinga chaqirasiz?', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        ListTile(
          leading: const Icon(Icons.extension_rounded),
          title: const Text('Shaxmat'),
          onTap: () => Navigator.pop(c, 'chess'),
        ),
        ListTile(
          leading: const Icon(Icons.circle_outlined),
          title: const Text('Shashka'),
          onTap: () => Navigator.pop(c, 'checkers'),
        ),
        const SizedBox(height: 8),
      ]),
    ),
  );
  if (game == null || !context.mounted) return;
  try {
    final (id, room) = await FriendsService.sendChallenge(friendUid, game);
    if (!context.mounted) return;
    Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => ChallengeWaitScreen(
                friendUid: friendUid, game: game, challengeId: id, room: room)));
  } catch (e) {
    if (context.mounted) toast(context, e is String ? e : 'Xatolik: ${AuthService.errorText(e)}');
  }
}
