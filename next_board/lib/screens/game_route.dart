import 'package:flutter/widgets.dart';
import 'billiard_screen.dart';
import 'game_screen.dart';

/// Online xona uchun to'g'ri o'yin ekranini tanlaydi (billiard alohida ekranda o'ynaladi).
Widget onlineGameScreen(String game, String room) => game == 'billiard'
    ? BilliardScreen(mode: 'online', room: room)
    : GameScreen(game: game, mode: 'online', room: room, timeMs: 600000);
