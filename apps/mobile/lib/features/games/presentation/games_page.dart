import 'package:flutter/material.dart';
import 'dart:math';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/design_tokens.dart';
import '../data/game_session.dart';

class GamesPage extends StatelessWidget {
  const GamesPage({super.key});

  static const games = [
    ('Domino', Icons.grid_view_rounded, '28-tile room table'),
    ('Jackaroo', Icons.stars_rounded, 'Cards, pieces, safe zone'),
    ('Ludo', Icons.casino_rounded, 'Dice, pieces, captures'),
    ('تركس', Icons.style_rounded, 'Four-player partnership card game'),
    ('Mafia', Icons.person_search_rounded, 'Social deduction and roles'),
    ('Tarneeb', Icons.style_rounded, 'Bid, trump, tricks'),
    ('Baloot', Icons.credit_card_rounded, 'Bids and trick scoring'),
    (
      'مين الكذاب',
      Icons.record_voice_over_rounded,
      'Quick questions and voting',
    ),
    ('UNO', Icons.filter_3_rounded, 'Matching-card play'),
    ('Chess', Icons.extension_rounded, 'Turn-based chess'),
    ('أسرع لاعب', Icons.bolt_rounded, 'Fast word responses'),
    ('تحدي الأصوات', Icons.graphic_eq_rounded, 'Voice imitation vote'),
    ('قصة جماعية', Icons.auto_stories_rounded, 'Each player adds a line'),
    ('لغز صوتي', Icons.psychology_rounded, 'Voice puzzle race'),
    ('تحدي الجرأة', Icons.emoji_emotions_rounded, 'Safe funny challenges'),
  ];

  static const _namesBySlug = {
    'domino': 'Domino',
    'jackaroo': 'Jackaroo',
    'ludo': 'Ludo',
    'trix': 'تركس',
    'mafia': 'Mafia',
    'tarneeb': 'Tarneeb',
    'baloot': 'Baloot',
    'liar': 'مين الكذاب',
    'uno': 'UNO',
    'chess': 'Chess',
    'fastest': 'أسرع لاعب',
    'voice-challenge': 'تحدي الأصوات',
    'story': 'قصة جماعية',
    'riddle': 'لغز صوتي',
    'dare': 'تحدي الجرأة',
  };

  static String nameFromSlug(String slug) => _namesBySlug[slug] ?? slug;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(strings.text('Room games', 'ألعاب الغرفة'))),
      body: GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.12,
        ),
        itemCount: games.length,
        itemBuilder: (context, index) {
          final game = games[index];
          return Card(
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () {
                final roomId = GoRouterState.of(
                  context,
                ).uri.queryParameters['roomId'];
                final uri = Uri(
                  path: '/games/${_gameSlug(game.$1)}',
                  queryParameters: roomId == null ? null : {'roomId': roomId},
                );
                context.push(uri.toString(), extra: game.$3);
              },
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(game.$2, size: 38),
                    const SizedBox(height: 10),
                    Text(
                      _localizedName(game.$1, strings),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  String _localizedName(String name, AppStrings strings) {
    const arabicNames = {
      'Domino': 'دومينو',
      'Jackaroo': 'جاكارو',
      'Ludo': 'لودو',
      'Mafia': 'مافيا',
      'Tarneeb': 'طرنيب',
      'Baloot': 'بلوت',
      'UNO': 'أونو',
      'Chess': 'شطرنج',
      'Quick questions and voting': 'أسئلة سريعة وتصويت',
    };
    return strings.isArabic ? (arabicNames[name] ?? name) : name;
  }

  String _gameSlug(String name) {
    const slugs = {
      'Domino': 'domino',
      'Jackaroo': 'jackaroo',
      'Ludo': 'ludo',
      'تركس': 'trix',
      'Mafia': 'mafia',
      'Tarneeb': 'tarneeb',
      'Baloot': 'baloot',
      'مين الكذاب': 'liar',
      'UNO': 'uno',
      'Chess': 'chess',
      'أسرع لاعب': 'fastest',
      'تحدي الأصوات': 'voice-challenge',
      'قصة جماعية': 'story',
      'لغز صوتي': 'riddle',
      'تحدي الجرأة': 'dare',
    };
    return slugs[name] ?? 'game';
  }
}

class GameSessionPage extends StatelessWidget {
  const GameSessionPage({
    required this.gameName,
    this.description = 'Room game session',
    super.key,
  });

  final String gameName;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Align(
        alignment: Alignment.bottomCenter,
        child: FractionallySizedBox(
          heightFactor: .75,
          widthFactor: 1,
          child: _GameSession(gameName: gameName, description: description),
        ),
      ),
    );
  }
}

class _GameSession extends StatefulWidget {
  const _GameSession({required this.gameName, required this.description});

  final String gameName;
  final String description;

  @override
  State<_GameSession> createState() => _GameSessionState();
}

class _GameSessionState extends State<_GameSession> {
  bool _active = false;
  bool _soloMode = false;
  final List<String> _players = [];
  RoomGameSession? _session;
  final TextEditingController _playerController = TextEditingController();
  String _actionText = '';
  int _dice = 1;
  int _turn = 0;
  String _winner = '';
  int? _liarIndex;
  String _liarSecretWord = '';
  String? _liarVoteTarget;
  String? _selectedJackarooCard;
  bool _liarVoting = false;
  String? _liarResult;
  final Map<String, int> _ludoPosition = {};
  final Map<String, int> _jackarooPositions = {};

  bool get _isLiarGame => widget.gameName == 'مين الكذاب';
  bool _hasInitialPlayer = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_hasInitialPlayer) return;
    _players.add(AppStrings.of(context).text('You', 'أنت'));
    _hasInitialPlayer = true;
  }

  @override
  void dispose() {
    _playerController.dispose();
    super.dispose();
  }

  void _start() {
    final strings = AppStrings.of(context);
    final minimumPlayers = _isLiarGame ? 3 : 2;
    if (_soloMode) {
      if (_players.isEmpty) _players.add(strings.text('You', 'أنت'));
      var computer = 1;
      while (_players.length < minimumPlayers) {
        _players.add('${strings.text('Player', 'لاعب')} $computer');
        computer++;
      }
    } else if (_players.length < minimumPlayers) {
      return;
    }

    _session = RoomGameSession(
      gameName: widget.gameName,
      players: List<String>.from(_players),
    );
    _session!.start();
    if (_isLiarGame) {
      _liarIndex = Random().nextInt(_players.length);
      _liarSecretWord = const [
        'شاورما',
        'منسف',
        'كبسة',
        'مقلوبة',
        'فلافل',
      ][Random().nextInt(5)];
      _session!.phase = 'Discussion';
      _session!.instructions = strings.liarRules;
    }
    if (widget.gameName == 'Mafia' && _players.isNotEmpty) {
      _session!.mafiaIndex = Random().nextInt(_players.length);
    }
    setState(() {
      _active = true;
      _dice = 1;
      _turn = 0;
      _winner = '';
      _liarVoting = false;
      _liarVoteTarget = null;
      _liarResult = null;
      _selectedJackarooCard = null;
      _ludoPosition.clear();
      _jackarooPositions.clear();
      for (final player in _players) {
        _ludoPosition[player] = 0;
        _jackarooPositions[player] = 0;
      }
    });
    _saveSession();
  }

  void _beginLiarVoting() {
    if (_session == null) return;
    setState(() {
      _liarVoting = true;
      _session!.phase = 'Voting';
    });
  }

  void _castLiarVote() {
    final target = _liarVoteTarget;
    if (_session == null || target == null || _liarIndex == null) return;
    final chosenIndex = _players.indexOf(target);
    final foundLiar = chosenIndex == _liarIndex;
    setState(() {
      _liarResult = foundLiar
          ? AppStrings.of(
              context,
            ).text('The group found the liar.', 'نجح التصويت في كشف الكاذب.')
          : AppStrings.of(
              context,
            ).text('The liar escaped the vote.', 'نجا الكاذب من التصويت.');
      _session!.phase = 'Result';
      _session!.recordVote(_players.first, target);
      _session!.rounds.add({
        'liar': _players[_liarIndex!],
        'secretWord': _liarSecretWord,
        'foundLiar': foundLiar,
      });
    });
    _saveSession();
  }

  Future<void> _saveSession() async {
    if (_session == null ||
        kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    final file = File(
      '/data/user/0/com.amirchat.mobile/files/amir_chat_game_sessions.json',
    );
    await file.parent.create(recursive: true);
    List<dynamic> sessions = [];
    if (await file.exists()) {
      sessions = jsonDecode(await file.readAsString()) as List;
    }
    sessions.insert(0, _session!.snapshot());
    await file.writeAsString(jsonEncode(sessions.take(100).toList()));
  }

  void _addPlayer(AppStrings strings) {
    final handle = _playerController.text.trim();
    if (handle.isEmpty || _players.length >= 12 || _players.contains(handle)) {
      return;
    }
    setState(() {
      _players.add(handle);
      _playerController.clear();
    });
  }

  Widget _buildLiarBoard(AppStrings strings) {
    final userIsLiar = _liarIndex == 0;
    return Column(
      children: [
        const SizedBox(height: 12),
        Text(strings.liarRules, textAlign: TextAlign.center),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          runSpacing: 6,
          children: _players
              .map(
                (player) => Chip(
                  avatar: const Icon(Icons.person_outline_rounded, size: 16),
                  label: Text(player),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 12),
        if (_liarResult == null && !_liarVoting)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AmirColors.gold.withValues(alpha: .1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AmirColors.gold.withValues(alpha: .3)),
            ),
            child: Text(
              userIsLiar
                  ? strings.text(
                      'You are the liar. Blend in and avoid the vote.',
                      'أنت الكاذب. حاول الاندماج وتجنب التصويت.',
                    )
                  : '${strings.text('Secret word', 'الكلمة السرية')}: $_liarSecretWord',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AmirColors.gold,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        if (_liarVoting && _liarResult == null) ...[
          Text(strings.voteForLiar),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: _players.skip(1).map((player) {
              return ChoiceChip(
                label: Text(player),
                selected: _liarVoteTarget == player,
                onSelected: (selected) =>
                    setState(() => _liarVoteTarget = selected ? player : null),
              );
            }).toList(),
          ),
        ],
        if (_liarResult != null) ...[
          Text(
            _liarResult!,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AmirColors.gold,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text('${strings.text('Liar', 'الكاذب')}: ${_players[_liarIndex!]}'),
          Text(
            '${strings.text('Secret word', 'الكلمة السرية')}: $_liarSecretWord',
          ),
        ],
      ],
    );
  }

  void _play() {
    if (_session == null) return;
    if (widget.gameName == 'Jackaroo') {
      _playJackarooCard();
      return;
    }
    if (widget.gameName == 'Ludo') {
      final dice = Random().nextInt(6) + 1;
      final player = _players[_turn % _players.length];
      var position = _ludoPosition[player] ?? 0;
      if (position == 0 && dice != 6) {
        _session!.addPoints(player, 0);
      } else {
        position = (position + dice).clamp(0, 40);
        _ludoPosition[player] = position;
        _session!.addPoints(player, dice);
        if (position >= 40) _winner = player;
      }
      _session!.rounds.add({
        'round': _session!.round,
        'player': player,
        'dice': dice,
        'position': position,
      });
      _session!.nextRound();
      _saveSession();
      setState(() {
        _dice = dice;
        if (_winner.isEmpty) _turn = (_turn + 1) % _players.length;
      });
      return;
    }
    final next = Random().nextInt(6) + 1;
    final current = _players[(_session!.round - 1) % _players.length];
    _session!.addPoints(current, next);
    _session!.rounds.add({
      'round': _session!.round,
      'player': current,
      'result': next,
    });
    _session!.nextRound();
    _saveSession();
    setState(() {});
  }

  void _playDominoTile(String tile) {
    final session = _session;
    if (session == null || widget.gameName != 'Domino') return;
    final player = _players[_turn % _players.length];
    final pieces = tile.split('|').map(int.parse).toList();
    final chain = session.board;
    if (chain.isNotEmpty) {
      final firstTile = chain.first.split('|').map(int.parse).toList();
      final lastTile = chain.last.split('|').map(int.parse).toList();
      final leftEnd = firstTile.first;
      final rightEnd = lastTile.last;
      if (pieces.first == rightEnd) {
        chain.add(tile);
      } else if (pieces.last == rightEnd) {
        chain.add('${pieces.last}|${pieces.first}');
      } else if (pieces.last == leftEnd) {
        chain.insert(0, tile);
      } else if (pieces.first == leftEnd) {
        chain.insert(0, '${pieces.last}|${pieces.first}');
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.of(context).text(
                'That tile does not match either end.',
                'هذه القطعة لا تطابق أي طرف.',
              ),
            ),
          ),
        );
        return;
      }
    } else {
      chain.add(tile);
    }

    session.hands[player]!.remove(tile);
    session.rounds.add({
      'round': session.round,
      'player': player,
      'tile': tile,
    });
    if (session.hands[player]!.isEmpty) {
      _winner = player;
    } else {
      _turn = (_turn + 1) % _players.length;
      session.nextRound();
    }
    session.cards = List<String>.from(
      session.hands[_players[_turn % _players.length]] ?? const [],
    );
    setState(() {});
    _saveSession();
  }

  void _drawDominoTile() {
    final session = _session;
    if (session == null || widget.gameName != 'Domino') return;
    final player = _players[_turn % _players.length];
    if (session.dominoBoneyard.isNotEmpty) {
      session.hands[player]!.add(session.dominoBoneyard.removeLast());
    } else {
      _turn = (_turn + 1) % _players.length;
      session.nextRound();
    }
    session.cards = List<String>.from(
      session.hands[_players[_turn % _players.length]] ?? const [],
    );
    setState(() {});
    _saveSession();
  }

  void _playJackarooCard() {
    final session = _session;
    final card = _selectedJackarooCard;
    if (session == null || card == null || widget.gameName != 'Jackaroo') {
      return;
    }
    final player = _players[_turn % _players.length];
    final steps = switch (card) {
      'A' => 1,
      'J' => 11,
      'Q' => 12,
      'K' => 13,
      '4' => -4,
      _ => int.tryParse(card) ?? 0,
    };
    final position = ((_jackarooPositions[player] ?? 0) + steps).clamp(0, 40);
    _jackarooPositions[player] = position;
    session.hands[player]!.remove(card);
    session.rounds.add({
      'round': session.round,
      'player': player,
      'card': card,
      'position': position,
    });
    if (position >= 40) {
      _winner = player;
    } else {
      if (session.jackarooDeck.isNotEmpty) {
        session.hands[player]!.add(session.jackarooDeck.removeLast());
      }
      _turn = (_turn + 1) % _players.length;
      session.nextRound();
    }
    session.board = _players
        .map((name) => '$name: ${_jackarooPositions[name] ?? 0}/40')
        .toList();
    session.cards = List<String>.from(
      session.hands[_players[_turn % _players.length]] ?? const [],
    );
    setState(() => _selectedJackarooCard = null);
    _saveSession();
  }

  void _submitAction(String action) {
    if (_session == null) return;
    final current = _players[(max(1, _session!.round) - 1) % _players.length];
    _session!.addPoints(current, 5);
    _session!.rounds.add({
      'round': _session!.round,
      'player': current,
      'action': action,
    });
    _session!.nextRound();
    _saveSession();
    setState(() {
      _actionText = '';
    });
  }

  String _gameTitle(AppStrings strings) {
    if (!strings.isArabic) {
      return widget.gameName == 'مين الكذاب' ? 'The Liar' : widget.gameName;
    }
    return switch (widget.gameName) {
      'Domino' => 'دومينو',
      'Jackaroo' => 'جاكارو',
      'Ludo' => 'لودو',
      'Mafia' => 'مافيا',
      'Tarneeb' => 'طرنيب',
      'Baloot' => 'بلوت',
      'UNO' => 'أونو',
      'Chess' => 'شطرنج',
      'مين الكذاب' => 'مين الكذاب',
      'Room game session' => 'جلسة لعبة الغرفة',
      _ => widget.gameName,
    };
  }

  String _localizedInstructions(AppStrings strings) {
    if (!strings.isArabic) return _session!.instructions;
    return switch (widget.gameName) {
      'Domino' => 'طابق أحد طرفي القطعة مع أحد طرفي الطاولة.',
      'Jackaroo' =>
        'اختر ورقة لتحريك قطعتك على المسار؛ أول من يصل إلى 40 يفوز.',
      'Mafia' => 'اختر هدفاً في الليل، ثم ناقشوا وصوّتوا في النهار.',
      _ => _session!.instructions,
    };
  }

  String _gameDescription(AppStrings strings) {
    if (!strings.isArabic) return widget.description;
    return switch (widget.gameName) {
      'Domino' => 'طاولة دومينو من 28 قطعة.',
      'Jackaroo' => 'أوراق اللعب والقطع ومنطقة الأمان.',
      'Ludo' => 'ارمِ النرد وحرّك القطع وحاول الوصول إلى النهاية.',
      'مين الكذاب' => strings.liarRules,
      'Room game session' => 'جلسة لعبة محلية داخل الغرفة.',
      _ => widget.description,
    };
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final minimumPlayers = _isLiarGame ? 3 : 2;
    final canStart = _soloMode || _players.length >= minimumPlayers;
    return Material(
      color: const Color(0xFF141418),
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _gameTitle(strings),
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              Text(
                _gameDescription(strings),
                style: const TextStyle(color: Color(0xFFA1A1AA)),
              ),
              const SizedBox(height: 20),
              if (!_active) ...[
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    strings.gameMode,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: Text(strings.groupMode),
                      selected: !_soloMode,
                      onSelected: (_) => setState(() => _soloMode = false),
                    ),
                    ChoiceChip(
                      label: Text(strings.soloMode),
                      selected: _soloMode,
                      onSelected: (_) => setState(() {
                        _soloMode = true;
                        if (_players.isEmpty) {
                          _players.add(strings.text('You', 'أنت'));
                        }
                      }),
                    ),
                  ],
                ),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _playerController,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _addPlayer(strings),
                        decoration: InputDecoration(
                          hintText: strings.playerHandle,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: strings.addPlayer,
                      onPressed: _players.length >= 12
                          ? null
                          : () => _addPlayer(strings),
                      icon: const Icon(Icons.person_add_rounded),
                    ),
                  ],
                ),
                Wrap(
                  children: _players
                      .map(
                        (player) => Chip(
                          label: Text(player),
                          onDeleted: () =>
                              setState(() => _players.remove(player)),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 12),
              ],
              Expanded(
                child: SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _session?.phase ??
                              strings.text(
                                _soloMode
                                    ? 'Solo mode is ready'
                                    : 'Add $minimumPlayers or more players',
                                _soloMode
                                    ? 'النمط الفردي جاهز'
                                    : 'أضف $minimumPlayers لاعبين على الأقل',
                              ),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (!_active && _soloMode)
                          Text(
                            strings.soloGameNotice,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Color(0xFFA1A1AA),
                              fontSize: 12,
                            ),
                          ),
                        if (_session != null && _isLiarGame)
                          _buildLiarBoard(strings),
                        if (_session != null && !_isLiarGame) ...[
                          Text(
                            _session!.scores.entries
                                .map((entry) => '${entry.key}: ${entry.value}')
                                .join(' · '),
                          ),
                          const SizedBox(height: 16),
                          if (widget.gameName == 'Ludo') ...[
                            Text(
                              _winner.isNotEmpty
                                  ? '${strings.text('Winner', 'الفائز')}: $_winner'
                                  : '${strings.text('Turn', 'الدور')}: ${_players[_turn % _players.length]}',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text('${strings.text('Dice', 'النرد')}: $_dice'),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: _players.map((player) {
                                final position = _ludoPosition[player] ?? 0;
                                return Chip(
                                  label: Text('$player · $position/40'),
                                  avatar: const Icon(
                                    Icons.casino_rounded,
                                    size: 16,
                                  ),
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 8),
                            LinearProgressIndicator(
                              value:
                                  ((_ludoPosition[_players[_turn %
                                          _players.length]] ??
                                      0) /
                                  40),
                            ),
                          ],
                          if (widget.gameName == 'Domino' ||
                              widget.gameName == 'Jackaroo')
                            Text(
                              '${strings.turn}: ${_players[_turn % _players.length]}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          Text(
                            _localizedInstructions(strings),
                            textAlign: TextAlign.center,
                          ),
                          if (widget.gameName == 'Domino') ...[
                            const SizedBox(height: 12),
                            Text(strings.dominoTable),
                            Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 6,
                              children: _session!.board.isEmpty
                                  ? [
                                      Chip(
                                        label: Text(
                                          strings.text('Empty', 'فارغة'),
                                        ),
                                      ),
                                    ]
                                  : _session!.board
                                        .map(
                                          (tile) => Chip(
                                            label: Text(
                                              tile.replaceAll('|', '  •  '),
                                              textDirection: TextDirection.ltr,
                                            ),
                                          ),
                                        )
                                        .toList(),
                            ),
                            const SizedBox(height: 8),
                            Text(strings.yourTiles),
                            Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 6,
                              children: _session!.cards
                                  .map(
                                    (tile) => ActionChip(
                                      label: Text(
                                        tile.replaceAll('|', '  •  '),
                                        textDirection: TextDirection.ltr,
                                      ),
                                      onPressed: () => _playDominoTile(tile),
                                    ),
                                  )
                                  .toList(),
                            ),
                            Text(
                              '${strings.text('Boneyard', 'قطع السحب')}: ${_session!.dominoBoneyard.length}',
                              textDirection: TextDirection.rtl,
                            ),
                          ],
                          if (widget.gameName == 'Jackaroo') ...[
                            const SizedBox(height: 12),
                            Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 6,
                              children: _session!.board
                                  .map((piece) => Chip(label: Text(piece)))
                                  .toList(),
                            ),
                            Text(strings.yourTiles),
                            Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 6,
                              children: _session!.cards
                                  .map(
                                    (card) => ChoiceChip(
                                      label: Text(card),
                                      selected: _selectedJackarooCard == card,
                                      onSelected: (selected) => setState(
                                        () => _selectedJackarooCard = selected
                                            ? card
                                            : null,
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ],
                          if (_session!.board.isNotEmpty &&
                              widget.gameName != 'Domino' &&
                              widget.gameName != 'Jackaroo') ...[
                            const SizedBox(height: 12),
                            Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 6,
                              runSpacing: 6,
                              children: _session!.board
                                  .take(24)
                                  .map((piece) => Chip(label: Text(piece)))
                                  .toList(),
                            ),
                          ],
                          if (_session!.cards.isNotEmpty &&
                              widget.gameName != 'Domino' &&
                              widget.gameName != 'Jackaroo') ...[
                            const SizedBox(height: 10),
                            Text(
                              '${strings.text('Cards', 'الأوراق')}: ${_session!.cards.take(12).join('  ·  ')}',
                              textAlign: TextAlign.center,
                            ),
                          ],
                          if (widget.gameName != 'Domino' &&
                              widget.gameName != 'Jackaroo') ...[
                            const SizedBox(height: 12),
                            TextField(
                              onChanged: (value) =>
                                  setState(() => _actionText = value),
                              decoration: InputDecoration(
                                hintText: strings.text(
                                  'Player action / answer',
                                  'حركة اللاعب أو الإجابة',
                                ),
                              ),
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              FilledButton(
                onPressed: !_active
                    ? (canStart ? _start : null)
                    : _isLiarGame
                    ? (_liarResult != null
                          ? _start
                          : (_liarVoting
                                ? (_liarVoteTarget == null
                                      ? null
                                      : _castLiarVote)
                                : _beginLiarVoting))
                    : _winner.isNotEmpty
                    ? _start
                    : widget.gameName == 'Domino'
                    ? _drawDominoTile
                    : widget.gameName == 'Jackaroo'
                    ? (_selectedJackarooCard == null ? null : _play)
                    : () {
                        if (_actionText.trim().isEmpty) {
                          _play();
                        } else {
                          _submitAction(_actionText);
                        }
                      },
                child: Text(
                  !_active
                      ? strings.startGame
                      : _isLiarGame
                      ? (_liarResult != null
                            ? strings.nextRound
                            : (_liarVoting
                                  ? strings.castVote
                                  : strings.text(
                                      'Start voting',
                                      'بدء التصويت',
                                    )))
                      : _winner.isNotEmpty
                      ? strings.nextRound
                      : widget.gameName == 'Domino'
                      ? strings.drawTile
                      : widget.gameName == 'Jackaroo'
                      ? strings.playCard
                      : strings.nextTurn,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
