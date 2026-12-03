import 'package:flutter/material.dart' hide Text;
import '../i18n.dart';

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
];

GameInfo gameInfo(String id) => kGames.firstWhere((g) => g.id == id, orElse: () => kGames.first);
String gameName(String id) => gameInfo(id).name;
String gameNameLc(String id) => gameInfo(id).name.toLowerCase();
