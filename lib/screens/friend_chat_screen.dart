import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../services/friends_service.dart';
import '../services/notifier.dart';
import '../services/user_service.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'challenge_flow.dart';

class FriendChatScreen extends StatefulWidget {
  final String friendUid, name;
  final String? photo;
  const FriendChatScreen({super.key, required this.friendUid, required this.name, this.photo});
  @override
  State<FriendChatScreen> createState() => _FriendChatScreenState();
}

class _FriendChatScreenState extends State<FriendChatScreen> {
  final ctrl = TextEditingController();
  String myName = 'Siz';

  @override
  void initState() {
    super.initState();
    Notifier.instance.openChatWith = widget.friendUid;
    UserService.ref(FriendsService.uid).get().then((s) {
      if (mounted) myName = (s.data()?['name'] ?? 'Siz') as String;
    });
  }

  @override
  void dispose() {
    if (Notifier.instance.openChatWith == widget.friendUid) Notifier.instance.openChatWith = null;
    ctrl.dispose();
    super.dispose();
  }

  void _send() {
    final t = ctrl.text.trim();
    if (t.isEmpty) return;
    ctrl.clear();
    FriendsService.say(widget.friendUid, myName, t).catchError((e) {
      if (mounted) toast(context, 'Xabar yuborilmadi');
    });
  }

  @override
  Widget build(BuildContext context) {
    final me = FriendsService.uid;
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Container(
            padding: const EdgeInsets.fromLTRB(4, 6, 8, 6),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.line))),
            child: Row(children: [
              IconButton(
                icon: const Icon(Icons.chevron_left_rounded, size: 30),
                onPressed: () => Navigator.maybePop(context),
              ),
              Avatar(widget.name, photo: widget.photo, size: 38),
              const SizedBox(width: 10),
              Expanded(
                child: Text(widget.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              ),
              TextButton.icon(
                onPressed: () => startChallenge(context, widget.friendUid),
                icon: const Icon(Icons.sports_esports_rounded, size: 20),
                label: const Text('Chaqirish'),
              ),
            ]),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FriendsService.messages(widget.friendUid),
              builder: (c, s) {
                final docs = (s.data?.docs ?? []).reversed.toList();
                if (docs.isEmpty) {
                  return const Center(
                      child: Text('Hozircha xabarlar yo\u2018q.\nBirinchi bo\u2018lib yozing!',
                          textAlign: TextAlign.center, style: TextStyle(color: C.muted)));
                }
                return ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.all(12),
                  itemCount: docs.length,
                  itemBuilder: (c, i) {
                    final d = docs[i].data();
                    final mine = d['uid'] == me;
                    return Align(
                      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .75),
                        margin: const EdgeInsets.symmetric(vertical: 3),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                        decoration: BoxDecoration(
                          color: mine ? Colors.white : C.card2,
                          borderRadius: BorderRadius.only(
                            topLeft: const Radius.circular(16),
                            topRight: const Radius.circular(16),
                            bottomLeft: Radius.circular(mine ? 16 : 4),
                            bottomRight: Radius.circular(mine ? 4 : 16),
                          ),
                        ),
                        child: Text('${d['text'] ?? ''}',
                            style: TextStyle(color: mine ? Colors.black : Colors.white)),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: ctrl,
                  onSubmitted: (_) => _send(),
                  textInputAction: TextInputAction.send,
                  decoration: InputDecoration(
                    hintText: 'Xabar yozing...',
                    filled: true,
                    fillColor: C.card2,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              IconButton.filled(
                onPressed: _send,
                style: IconButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Colors.black),
                icon: const Icon(Icons.send_rounded),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
