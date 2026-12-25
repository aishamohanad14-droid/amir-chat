import 'dart:math';

class RoomGameSession {
  RoomGameSession({required this.gameName, required this.players});

  final String gameName;
  final List<String> players;
  final Map<String, int> scores = {};
  final List<Map<String, dynamic>> rounds = [];
  int round = 0;
  int? mafiaIndex;
  String phase = 'Lobby';
  String instructions = 'Waiting for players';
  List<String> board = [];
  List<String> cards = [];
  Map<String, int> votes = {};
  Map<String, List<String>> hands = {};
  List<String> dominoBoneyard = [];
  List<String> jackarooDeck = [];

  void start() {
    if (players.isEmpty) return;
    round = 1;
    for (final player in players) {
      scores[player] = scores[player] ?? 0;
    }
    phase = gameName == 'Mafia' ? 'Night' : 'Round';
    instructions = _instructionsForStart();
    board = _boardForGame();
    cards = _cardsForGame();
    if (gameName == 'Domino') _dealDomino();
    if (gameName == 'Jackaroo') _dealJackaroo();
  }

  void _dealDomino() {
    final tiles = <String>[
      for (var left = 0; left <= 6; left++)
        for (var right = left; right <= 6; right++) '$left|$right',
    ]..shuffle(Random());
    final handSize = players.length == 2 ? 7 : 5;
    for (final player in players) {
      hands[player] = List<String>.generate(
        handSize,
        (_) => tiles.removeLast(),
      );
    }
    dominoBoneyard = tiles;
    board = [];
    cards = List<String>.from(hands[players.first]!);
  }

  void _dealJackaroo() {
    const ranks = [
      'A',
      '2',
      '3',
      '4',
      '5',
      '6',
      '7',
      '8',
      '9',
      '10',
      'J',
      'Q',
      'K',
    ];
    jackarooDeck = [
      for (var suit = 0; suit < 4; suit++)
        for (final rank in ranks) rank,
    ]..shuffle(Random());
    for (final player in players) {
      hands[player] = List<String>.generate(
        4,
        (_) => jackarooDeck.removeLast(),
      );
    }
    cards = List<String>.from(hands[players.first]!);
    board = players.map((player) => '$player: 0/40').toList();
  }

  String _instructionsForStart() {
    switch (gameName) {
      case 'Mafia':
        return 'Night: Mafia choose a target, Doctor chooses protection, Police investigates.';
      case 'Trix':
      case 'Tarneeb':
      case 'Baloot':
        return 'Bid first, choose trump, then play tricks in turn.';
      case 'Jackaroo':
        return 'Choose a card, move a piece, or enter the safe zone.';
      case 'Ludo':
        return 'Roll 6 to enter. Capture opponents and reach home.';
      case 'Domino':
        return 'Match a tile edge. Highest score wins the table.';
      case 'مين الكذاب':
        return 'One player is secretly the liar. Ask questions, then vote.';
      case 'أسرع لاعب':
        return 'Hear the word and give the fastest valid answer.';
      case 'تحدي الأصوات':
        return 'Copy the requested sound; players vote for the best performance.';
      case 'قصة جماعية':
        return 'Each player adds one sentence. The host keeps the story safe.';
      case 'لغز صوتي':
        return 'Answer the spoken riddle first. Speed wins a point.';
      case 'تحدي الجرأة':
        return 'Complete a safe funny challenge or pass.';
      default:
        return 'Take turns and play by room rules.';
    }
  }

  List<String> _boardForGame() {
    switch (gameName) {
      case 'Ludo':
        return List<String>.generate(
          players.length * 4,
          (index) => '${players[index ~/ 4]} P${(index % 4) + 1}: Start',
        );
      case 'Jackaroo':
        return players.map((player) => '$player: Start').toList();
      case 'Domino':
        return ['Table: open'];
      case 'Chess':
        return ['White to move', 'Black to move'];
      default:
        return [];
    }
  }

  List<String> _cardsForGame() {
    switch (gameName) {
      case 'Jackaroo':
        return [];
      case 'Tarneeb':
      case 'Baloot':
      case 'UNO':
        return List<String>.generate(
          players.length * 4,
          (index) => 'Card ${(index % 13) + 1}',
        );
      default:
        return [];
    }
  }

  void addPoints(String player, int points) {
    scores[player] = (scores[player] ?? 0) + points;
  }

  String nextRound() {
    round += 1;
    if (gameName == 'Mafia') {
      phase = round.isOdd ? 'Night' : 'Day voting';
    } else {
      phase = 'Round $round';
    }
    return phase;
  }

  void recordVote(String voter, String target) {
    votes[target] = (votes[target] ?? 0) + 1;
    rounds.add({
      'round': round,
      'voter': voter,
      'target': target,
      'action': 'vote',
    });
  }

  String resolveVote() {
    if (votes.isEmpty) return 'No votes recorded';
    final sorted = votes.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final winner = sorted.first;
    addPoints(winner.key, 10);
    return '${winner.key} wins the vote with ${winner.value} vote(s)';
  }

  Map<String, dynamic> snapshot() => {
    'game': gameName,
    'phase': phase,
    'round': round,
    'players': players,
    'scores': scores,
    'rounds': rounds,
    'board': board,
    'hands': hands,
  };
}
