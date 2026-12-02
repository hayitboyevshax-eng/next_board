import 'package:flutter/material.dart';

/// Ilovadagi barcha o'yinlar haqida ma'lumot.
/// "birinchi" — birinchi yuruvchi tomon (ichki kodda `white`), "ikkinchi" — `black`.
class GameInfo {
  final String id, name, sub, firstName, secondName;
  final Color firstColor, secondColor;
  final IconData icon;
  const GameInfo(this.id, this.name, this.sub, this.icon,
      {this.firstName = 'Oq',
      this.secondName = 'Qora',
      this.firstColor = Colors.white,
      this.secondColor = const Color(0xFF0B0B0C)});
}

const kGames = <GameInfo>[
  GameInfo('chess', 'Shaxmat', 'Strategiya va aql o‘yini', Icons.extension_rounded),
  GameInfo('checkers', 'Shashka', 'Oddiy, lekin qiziqarli', Icons.circle_outlined),
  GameInfo('giveaway', 'Qarshi shashka', 'Kim yutqazsa, o‘sha yutadi', Icons.swap_horiz_rounded),
  GameInfo('reversi', 'Reversi', 'Raqib donalarini egallang', Icons.contrast_rounded,
      firstName: 'Qora', secondName: 'Oq', firstColor: Color(0xFF0B0B0C), secondColor: Colors.white),
  GameInfo('connect4', '4 qatorga', 'Birinchi bo‘lib 4 tasini tering', Icons.grid_view_rounded,
      firstName: 'Sariq', secondName: 'Qizil', firstColor: Color(0xFFFFC53D), secondColor: Color(0xFFEF4444)),
  GameInfo('gomoku', 'Gomoku', '5 ta qatorga tering', Icons.grid_on_rounded,
      firstName: 'Qora', secondName: 'Oq', firstColor: Color(0xFF0B0B0C), secondColor: Colors.white),
];

GameInfo gameInfo(String id) => kGames.firstWhere((g) => g.id == id, orElse: () => kGames.first);
String gameName(String id) => gameInfo(id).name;
String gameNameLc(String id) => gameInfo(id).name.toLowerCase();
