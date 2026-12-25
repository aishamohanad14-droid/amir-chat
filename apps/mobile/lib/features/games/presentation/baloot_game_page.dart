import 'package:flutter/material.dart';

import 'firebase_game_page.dart';

class BalootGamePage extends StatelessWidget {
  const BalootGamePage({required this.roomId, super.key});

  final String roomId;

  @override
  Widget build(BuildContext context) {
    return FirebaseGamePage(
      roomId: roomId,
      assetPath: 'assets/games/baloot/baloot.html',
      title: 'Baloot',
      fullScreen: true,
    );
  }
}
