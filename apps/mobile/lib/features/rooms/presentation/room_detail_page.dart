import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' show ImageFilter;
import '../../../core/auth/session_storage.dart';
import '../../../core/auth/auth_api.dart';
import '../../../core/data/dio_client.dart';
import '../../../core/state/active_room_overlay.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../features/preview/data/local_demo_data.dart';
import '../../../features/messages/data/messaging_client.dart';
import '../data/room_voice_client.dart';
import '../../../shared/widgets/amir_components.dart';

class RoomDetailPage extends StatefulWidget {
  const RoomDetailPage({
    required this.roomId,
    this.autoJoinFirstSeat = false,
    super.key,
  });

  final String roomId;
  final bool autoJoinFirstSeat;

  @override
  State<RoomDetailPage> createState() => _RoomDetailPageState();
}

class _RoomDetailPageState extends State<RoomDetailPage> {
  final GlobalKey<ScaffoldMessengerState> _roomMessengerKey =
      GlobalKey<ScaffoldMessengerState>();
  int? _selfSeatIndex;
  String? _currentUserId;
  String? _currentHandle;
  String? _currentDisplayName;
  String? _currentAvatarDataUrl;
  String? _currentAvatarUrl;
  MessagingClient? _chatClient;
  bool _chatUsingLocalFallback = true;
  bool _chatSocketConnected = false;
  RoomVoiceClient? _voiceClient;
  Map<String, dynamic>? _remoteRoomData;
  List<RoomVoiceSeat> _voiceSeats = [];
  bool _voiceUsingLocalFallback = true;
  bool _liveKitConnected = false;
  RoomVoiceDiagnostics _voiceDiagnostics = const RoomVoiceDiagnostics();
  String? _voiceError;
  String? _roomLoadError;
  String? _latestGiftAnnouncement;
  bool _roomLoading = true;
  bool _seatActionInProgress = false;
  bool _selfMuted = false;
  final List<String> _songs = [];
  final TextEditingController _chatController = TextEditingController();
  final List<ChatMessage> _roomMessages = [];
  final GlobalKey _roomChatAnchorKey = GlobalKey();
  final Random _luckyRandom = Random();
  static const _microphoneChannel = MethodChannel(
    'com.amirchat.mobile/microphone',
  );

  @override
  void initState() {
    super.initState();
    _loadCurrentHandle();
  }

  @override
  void dispose() {
    _chatController.dispose();
    _chatClient?.dispose();
    unawaited(_voiceClient?.dispose() ?? Future<void>.value());
    super.dispose();
  }

  Future<void> _loadCurrentHandle() async {
    final token = await SessionStorage().readToken();
    if (!mounted) return;
    if (token == null) {
      setState(() {
        _roomLoading = false;
        _roomLoadError = 'Sign in with a server account to open this room.';
      });
      return;
    }
    if (!token.startsWith('local-')) {
      try {
        final response = await AuthApi(createApiClient()).me(token);
        if (!mounted) return;
        final rawUser = response['user'];
        final user = rawUser is Map
            ? Map<String, dynamic>.from(rawUser)
            : response;
        setState(() {
          _currentUserId = user['id']?.toString();
          _currentHandle = user['handle']?.toString() ?? user['id']?.toString();
          _currentDisplayName =
              user['displayName']?.toString() ??
              user['name']?.toString() ??
              _currentHandle;
          _currentAvatarUrl = user['avatarUrl']?.toString();
        });
        final currentToken = await SessionStorage().readToken() ?? token;
        if (!mounted) return;
        await _connectRoomChat(currentToken);
        if (!mounted) return;
        await _connectRoomVoice(currentToken);
      } on DioException {
        if (mounted) {
          setState(() {
            _currentHandle = null;
            _roomLoading = false;
            _roomLoadError = 'Could not load this room from the server.';
          });
        }
      }
    }
    if (mounted) {
      setState(() {
        _roomLoading = false;
        _roomLoadError = 'A server account is required to open live rooms.';
      });
    }
  }

  Future<void> _connectRoomChat(String token) async {
    final client = MessagingClient(
      token: token,
      conversation: ChatConversation.room,
      roomId: widget.roomId,
    );
    _chatClient = client;
    client.onRoomEvent = _handleRoomEvent;
    try {
      final history = await client.connect(
        onMessage: _addRoomMessage,
        onConnectionChanged: (connected) {
          if (mounted) {
            setState(() {
              _chatSocketConnected = connected;
              if (!connected) _chatUsingLocalFallback = true;
            });
          }
        },
      );
      if (!mounted) return;
      setState(() {
        _chatUsingLocalFallback = history.isLocalFallback;
        _roomMessages
          ..clear()
          ..addAll(history.messages);
      });
    } on DioException {
      if (mounted) setState(() => _chatUsingLocalFallback = true);
    } on FormatException {
      if (mounted) setState(() => _chatUsingLocalFallback = true);
    }
  }

  void _handleRoomEvent(String event, Map<String, dynamic> payload) {
    if (!mounted) return;
    final strings = AppStrings.of(context);
    if (event == 'giftSent') {
      final gift = payload['gift'] is Map
          ? Map<String, dynamic>.from(payload['gift'] as Map)
          : const <String, dynamic>{};
      final sender = payload['sender'] is Map
          ? Map<String, dynamic>.from(payload['sender'] as Map)
          : const <String, dynamic>{};
      final receiver = payload['receiver'] is Map
          ? Map<String, dynamic>.from(payload['receiver'] as Map)
          : const <String, dynamic>{};
      final giftName = strings.isArabic
          ? gift['nameAr']?.toString() ?? ''
          : gift['nameEn']?.toString() ?? '';
      final senderName = sender['displayName']?.toString() ?? '';
      final receiverName = receiver['displayName']?.toString() ?? '';
      final message = strings.isArabic
          ? '$senderName أهدى $giftName إلى $receiverName'
          : '$senderName sent $giftName to $receiverName';
      setState(() => _latestGiftAnnouncement = message);
      _showRoomNotice(message);
      return;
    }
    final userId = payload['userId']?.toString();
    final value = payload['value']?.toString();
    if (value == null) return;
    final member = _voiceSeats.where((seat) => seat.userId == userId);
    final memberName = member.isEmpty
        ? strings.text('A room member', 'أحد أعضاء الغرفة')
        : member.first.displayName;
    final message = event == 'diceRolled'
        ? strings.text(
            '$memberName rolled $value.',
            'ألقى $memberName النرد وظهرت $value.',
          )
        : strings.text(
            '$memberName picked lucky number $value.',
            'اختار $memberName رقم الحظ $value.',
          );
    _showRoomNotice(message);
  }

  void _showRoomNotice(String message) {
    _showRoomSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AmirColors.elevated,
        content: Text(
          message,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  void _showRoomSnackBar(SnackBar snackBar) {
    if (!mounted) return;
    final messenger = _roomMessengerKey.currentState;
    if (messenger == null) {
      throw StateError('The room notification host is not mounted');
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(snackBar);
  }

  Widget _withRoomMessenger(Widget child) =>
      ScaffoldMessenger(key: _roomMessengerKey, child: child);

  Future<void> _connectRoomVoice(String token) async {
    final client = RoomVoiceClient();
    client.onDiagnosticsChanged = _onVoiceDiagnosticsChanged;
    Map<String, dynamic> room;
    try {
      room = await client.initialize(
        token: token,
        roomId: widget.roomId,
        onSeatsChanged: (seats) {
          if (!mounted) return;
          final ownSeat = seats.where((seat) => seat.userId == _currentUserId);
          setState(() {
            _voiceSeats = seats;
            _selfSeatIndex = ownSeat.isEmpty ? null : ownSeat.first.seatIndex;
            _selfMuted = ownSeat.isNotEmpty && ownSeat.first.isMuted;
          });
        },
      );
    } on DioException catch (error) {
      await client.dispose();
      if (!mounted) return;
      setState(() {
        _voiceUsingLocalFallback = true;
        _roomLoading = false;
        _roomLoadError = 'Could not load this room from the server.';
        _voiceError = error.response?.statusCode == 404
            ? 'This room is not connected to the voice server.'
            : 'Voice room unavailable: ${error.message ?? 'connection failed'}';
      });
      return;
    } on FormatException catch (error) {
      await client.dispose();
      if (mounted) {
        setState(() {
          _voiceUsingLocalFallback = true;
          _roomLoading = false;
          _roomLoadError = 'Could not load this room from the server.';
          _voiceError = error.message;
        });
      }
      return;
    }

    if (!mounted) {
      await client.dispose();
      return;
    }
    setState(() {
      _voiceClient = client;
      _voiceDiagnostics = client.diagnostics;
      _remoteRoomData = room;
      _voiceUsingLocalFallback = false;
      _roomLoading = false;
      _roomLoadError = null;
      _voiceError = null;
    });

    try {
      await client.connectVoice();
      if (!mounted) return;
      setState(() {
        _liveKitConnected = client.isConnected;
        _voiceError = null;
      });
      await _autoJoinFirstAvailableSeat(client);
    } catch (error) {
      if (mounted) {
        setState(() {
          _liveKitConnected = false;
          _voiceError = 'LiveKit connection failed: $error';
        });
      }
    }
  }

  void _onVoiceDiagnosticsChanged(RoomVoiceDiagnostics diagnostics) {
    if (!mounted) return;
    setState(() {
      _voiceDiagnostics = diagnostics;
      _liveKitConnected =
          diagnostics.connectionStatus == RoomVoiceConnectionStatus.connected;
      if (diagnostics.connectionStatus == RoomVoiceConnectionStatus.error) {
        _voiceError = diagnostics.error;
      } else if (diagnostics.connectionStatus ==
          RoomVoiceConnectionStatus.connected) {
        _voiceError = null;
      }
    });
  }

  Future<void> _autoJoinFirstAvailableSeat(RoomVoiceClient client) async {
    if (!mounted || !widget.autoJoinFirstSeat || _selfSeatIndex != null) {
      return;
    }
    final strings = AppStrings.of(context);
    if (mounted) setState(() => _seatActionInProgress = true);
    var seatJoined = false;
    try {
      if (!await _requestMicrophonePermission()) {
        _showVoiceMessage(
          strings.text(
            'Allow microphone access to take the first available seat.',
            'اسمح باستخدام الميكروفون للجلوس في أول مقعد متاح.',
          ),
        );
        return;
      }
      if (!mounted) return;

      final seatCount = (client.room?['seatCount'] as num?)?.toInt();
      if (seatCount == null || seatCount < 1) {
        throw const FormatException('Room seat capacity is unavailable');
      }
      final firstAvailableSeat = await client.joinFirstAvailableSeat(seatCount);
      if (firstAvailableSeat == null) {
        _showVoiceMessage(
          strings.text(
            'No voice seats are available in this room.',
            'لا توجد مقاعد صوتية متاحة في هذه الغرفة.',
          ),
        );
        return;
      }
      seatJoined = true;
      if (mounted) {
        setState(() {
          _selfSeatIndex = firstAvailableSeat;
          _selfMuted = false;
        });
      }
      try {
        await client.refreshSeats();
      } catch (_) {
        if (mounted) {
          _showVoiceMessage(
            strings.text(
              'Seat joined, but the room seat list has not refreshed yet.',
              'تم الانضمام إلى المقعد، لكن قائمة المقاعد لم تتحدث بعد.',
            ),
          );
        }
      }
      try {
        await client.connectVoice();
      } catch (error) {
        if (!mounted) return;
        final message = roomVoiceConnectionErrorMessage(
          error,
          isArabic: strings.isArabic,
        );
        setState(() {
          _liveKitConnected = client.isConnected;
          _voiceError = message;
        });
        _showVoiceMessage(message);
        return;
      }
      if (mounted) {
        setState(() {
          _liveKitConnected = client.isConnected;
          _voiceError = null;
        });
      }
    } on DioException catch (error) {
      if (!mounted) return;
      final response = error.response?.data;
      final serverMessage = response is Map
          ? response['message']?.toString()
          : null;
      final message = seatJoined
          ? roomVoiceConnectionErrorMessage(error, isArabic: strings.isArabic)
          : error.response?.statusCode == 401
          ? strings.text(
              'Your session expired. Sign in again and retry.',
              'انتهت الجلسة. سجّل الدخول مجدداً ثم أعد المحاولة.',
            )
          : serverMessage ??
                strings.text(
                  'Could not join a voice seat. Please try again.',
                  'تعذر الانضمام إلى مقعد صوتي. حاول مجدداً.',
                );
      setState(() {
        _liveKitConnected = client.isConnected;
        _voiceError = message;
      });
      _showVoiceMessage(message);
    } on FormatException catch (error) {
      if (!mounted) return;
      setState(() => _voiceError = error.message);
      _showVoiceMessage(error.message);
    } finally {
      if (mounted) setState(() => _seatActionInProgress = false);
    }
  }

  Future<bool> _requestMicrophonePermission() async {
    try {
      return await _microphoneChannel.invokeMethod<bool>('requestPermission') ==
          true;
    } on PlatformException {
      return false;
    }
  }

  Future<void> _joinVoiceSeat(int seatIndex) async {
    if (_seatActionInProgress) return;
    final strings = AppStrings.of(context);
    final client = _voiceClient;
    if (client == null) {
      _showVoiceMessage(
        'Voice seats are available only in rooms connected to the API.',
      );
      return;
    }
    setState(() => _seatActionInProgress = true);
    try {
      if (!await _requestMicrophonePermission()) {
        _showVoiceMessage('Microphone permission is required to take a seat.');
        return;
      }
      if (!mounted) return;
      await client.joinSeat(seatIndex);
      if (!mounted) return;
      setState(() {
        _selfSeatIndex = seatIndex;
        _selfMuted = false;
        _voiceError = null;
      });
      try {
        await client.refreshSeats();
      } catch (_) {
        if (mounted) {
          _showVoiceMessage(
            strings.text(
              'Seat joined, but the room seat list has not refreshed yet.',
              'تم الانضمام إلى المقعد، لكن قائمة المقاعد لم تتحدث بعد.',
            ),
          );
        }
      }
      if (!mounted) return;
      try {
        await client.connectVoice();
      } catch (error) {
        if (!mounted) return;
        final message = roomVoiceConnectionErrorMessage(
          error,
          isArabic: strings.isArabic,
        );
        setState(() {
          _liveKitConnected = client.isConnected;
          _voiceError = message;
        });
        _showVoiceMessage(message);
        return;
      }
      if (!mounted) return;
      setState(() {
        _liveKitConnected = client.isConnected;
        _voiceError = null;
      });
    } catch (error) {
      if (!mounted) return;
      final message = roomVoiceErrorMessage(error, isArabic: strings.isArabic);
      setState(() {
        _liveKitConnected = client.isConnected;
        _voiceError = message;
      });
      _showVoiceMessage(message);
    } finally {
      if (mounted) setState(() => _seatActionInProgress = false);
    }
  }

  Future<void> _toggleVoiceMute() async {
    final client = _voiceClient;
    if (_selfSeatIndex == null) return;
    final nextMuted = !_selfMuted;
    if (client == null) {
      setState(() => _selfMuted = nextMuted);
      return;
    }
    if (!nextMuted) {
      final permissionGranted = await _requestMicrophonePermission();
      if (!mounted) return;
      if (!permissionGranted) {
        _showVoiceMessage('Microphone permission is required to unmute.');
        return;
      }
    }
    try {
      await client.setMuted(nextMuted);
      if (mounted) {
        setState(() {
          _liveKitConnected = true;
          _voiceError = null;
        });
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _liveKitConnected = client.isConnected;
        _voiceError = 'Could not update microphone state: $error';
      });
      _showVoiceMessage(_voiceError!);
    }
  }

  Future<void> _leaveVoiceSeat() async {
    if (_seatActionInProgress) return;
    final client = _voiceClient;
    if (client == null) {
      setState(() {
        _selfSeatIndex = null;
        _selfMuted = false;
      });
      return;
    }
    setState(() => _seatActionInProgress = true);
    try {
      await client.leaveSeat();
      if (mounted) {
        setState(() {
          _liveKitConnected = true;
          _voiceError = null;
        });
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _liveKitConnected = client.isConnected;
        _voiceError = 'Could not leave the voice seat: $error';
      });
      _showVoiceMessage(_voiceError!);
    } finally {
      if (mounted) setState(() => _seatActionInProgress = false);
    }
  }

  void _showVoiceMessage(String message) {
    _showRoomSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF7F1D1D),
        content: Text(
          message,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Future<void> _showExitOptions() async {
    final strings = AppStrings.of(context);
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: strings.text('Room options', 'خيارات الغرفة'),
      barrierColor: Colors.black.withValues(alpha: .45),
      transitionDuration: AmirMotion.standard,
      pageBuilder: (dialogContext, _, _) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 9, sigmaY: 9),
        child: Center(
          child: Material(
            color: Colors.transparent,
            child: Padding(
              padding: const EdgeInsets.all(AmirSpace.xl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    strings.text('Leave this room?', 'مغادرة الغرفة؟'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: AmirSpace.xl),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _RoomExitAction(
                        icon: Icons.open_in_full_rounded,
                        label: strings.text('Keep', 'إبقاء'),
                        onTap: () {
                          activeRoomOverlay.minimize(
                            id: widget.roomId,
                            title:
                                _remoteRoomData?['title']?.toString() ??
                                strings.rooms,
                            closeRoom: _leaveRoomAndExit,
                          );
                          Navigator.pop(dialogContext);
                          context.go('/messages');
                        },
                      ),
                      const SizedBox(width: AmirSpace.xxl),
                      _RoomExitAction(
                        icon: Icons.call_end_rounded,
                        label: strings.text('Leave', 'خروج'),
                        onTap: () {
                          Navigator.pop(dialogContext);
                          unawaited(_leaveRoomAndExit());
                        },
                        danger: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: AmirSpace.md),
                  Text(
                    strings.text(
                      'Keep leaves the room connection active in the background.',
                      'الإبقاء يصغّر الغرفة مع استمرار الاتصال في الخلفية.',
                    ),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AmirColors.muted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      transitionBuilder: (context, animation, secondaryAnimation, child) =>
          FadeTransition(opacity: animation, child: child),
    );
  }

  Future<bool> _leaveRoomAndExit() async {
    if (_seatActionInProgress) return false;
    final client = _voiceClient;
    if (client != null) {
      setState(() => _seatActionInProgress = true);
      try {
        if (_selfSeatIndex != null) await client.leaveSeat();
        await client.dispose();
        _voiceClient = null;
        _chatClient?.dispose();
        _chatClient = null;
        activeRoomOverlay.clear();
        if (mounted) {
          setState(() {
            _selfSeatIndex = null;
            _liveKitConnected = false;
            _selfMuted = false;
          });
          context.go('/rooms');
        }
        return true;
      } catch (error) {
        if (mounted) {
          _showVoiceMessage(
            roomVoiceErrorMessage(
              error,
              isArabic: AppStrings.of(context).isArabic,
            ),
          );
        }
        return false;
      } finally {
        if (mounted) setState(() => _seatActionInProgress = false);
      }
    }
    _chatClient?.dispose();
    _chatClient = null;
    activeRoomOverlay.clear();
    if (mounted) context.go('/rooms');
    return true;
  }

  Future<void> _sendLuckyMessage(AppStrings strings) async {
    const messages = [
      (
        '✨ May this room bring you good news!',
        '✨ عسى هذه الغرفة تحمل لكم الأخبار الجميلة!',
      ),
      ('🍀 A little luck for everyone here!', '🍀 حظ جميل لكل الموجودين هنا!'),
      ('🌟 Good vibes and brighter moments!', '🌟 أجواء جميلة ولحظات أسعد!'),
      ('💛 Wishing everyone a wonderful day!', '💛 أتمنى لكم يوماً رائعاً!'),
      ('🎉 May your next wish come true!', '🎉 عسى أمنيتكم القادمة تتحقق!'),
    ];
    final message = messages[_luckyRandom.nextInt(messages.length)];
    final text = strings.isArabic ? message.$2 : message.$1;
    final client = _chatClient;
    if (client == null || _chatUsingLocalFallback) {
      _showVoiceMessage(strings.sendMessageFailed);
      return;
    }
    try {
      final sent = await client.send(
        body: text,
        senderName: _selfName(strings),
      );
      if (sent.isLocal) {
        if (mounted) _showVoiceMessage(strings.sendMessageFailed);
        return;
      }
      if (!mounted) return;
      _addRoomMessage(sent);
      _scrollToRoomChat();
    } on DioException {
      if (mounted) _showVoiceMessage(strings.sendMessageFailed);
    } on ArgumentError {
      if (mounted) _showVoiceMessage(strings.sendMessageFailed);
    }
  }

  void _requestRoomRoll(AppStrings strings, {required bool luckyNumber}) {
    final client = _chatClient;
    final sent = luckyNumber
        ? client?.rollLuckyNumber() ?? false
        : client?.rollDice() ?? false;
    if (!sent) _showVoiceMessage(strings.unavailable);
  }

  Future<void> _showRoomGiftSheet() async {
    final strings = AppStrings.of(context);
    final token = await SessionStorage().readToken();
    if (!mounted) return;
    if (token == null || token.startsWith('local-')) {
      _showVoiceMessage(strings.walletSignInRequired);
      return;
    }

    late final List<Map<String, dynamic>> gifts;
    try {
      final response = await createApiClient().get<List<dynamic>>('/api/gifts');
      gifts = (response.data ?? const [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    } on DioException {
      if (mounted) _showVoiceMessage(strings.unavailable);
      return;
    }
    if (!mounted) return;

    final recipients = _voiceSeats
        .where((seat) => seat.userId != _currentUserId)
        .toList();
    if (recipients.isEmpty) {
      _showVoiceMessage(
        strings.text(
          'Another participant must be seated to receive a gift.',
          'يجب أن يجلس مشارك آخر لاستلام الهدية.',
        ),
      );
      return;
    }

    String? selectedGiftId;
    String selectedCategory = 'all';
    String recipientId = recipients.first.userId;
    var sending = false;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AmirColors.surface,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          final visibleGifts = gifts.where((gift) {
            return selectedCategory == 'all' ||
                gift['category']?.toString() == selectedCategory;
          }).toList();
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                AmirSpace.lg,
                AmirSpace.sm,
                AmirSpace.lg,
                MediaQuery.viewInsetsOf(context).bottom + AmirSpace.md,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: recipientId,
                          decoration: InputDecoration(
                            labelText: strings.text('Recipient', 'المستلم'),
                          ),
                          items: recipients
                              .map(
                                (seat) => DropdownMenuItem(
                                  value: seat.userId,
                                  child: Text(
                                    seat.displayName.isEmpty
                                        ? (seat.handle ?? seat.userId)
                                        : seat.displayName,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (value) {
                            if (value != null) {
                              setSheetState(() => recipientId = value);
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: AmirSpace.sm),
                      IconButton(
                        tooltip: strings.wallet,
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          this.context.push('/wallet');
                        },
                        icon: const Icon(
                          Icons.account_balance_wallet_outlined,
                          color: AmirColors.gold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AmirSpace.md),
                  SizedBox(
                    height: 42,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        for (final category in [
                          ('all', strings.all),
                          ('warm', strings.giftCategoryWarm),
                          ('special', strings.giftCategorySpecial),
                          ('luck', strings.text('Luck', 'الحظ')),
                          ('country', strings.text('Country', 'الدولة')),
                          ('custom', strings.text('Custom', 'مخصص')),
                          ('cp', 'CP'),
                          ('vip', 'VIP'),
                          ('bag', strings.text('Bag', 'الحقيبة')),
                        ])
                          Padding(
                            padding: const EdgeInsetsDirectional.only(
                              end: AmirSpace.sm,
                            ),
                            child: ChoiceChip(
                              label: Text(category.$2),
                              selected: selectedCategory == category.$1,
                              onSelected:
                                  category.$1 == 'all' ||
                                      category.$1 == 'warm' ||
                                      category.$1 == 'special'
                                  ? (_) => setSheetState(
                                      () => selectedCategory = category.$1,
                                    )
                                  : null,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AmirSpace.md),
                  SizedBox(
                    height: 220,
                    child: GridView.builder(
                      itemCount: visibleGifts.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 4,
                            mainAxisSpacing: AmirSpace.sm,
                            crossAxisSpacing: AmirSpace.sm,
                            childAspectRatio: .82,
                          ),
                      itemBuilder: (context, index) {
                        final gift = visibleGifts[index];
                        final id = gift['id']?.toString() ?? '';
                        final selected = selectedGiftId == id;
                        final name = strings.isArabic
                            ? gift['nameAr']?.toString() ??
                                  gift['nameEn']?.toString() ??
                                  ''
                            : gift['nameEn']?.toString() ??
                                  gift['nameAr']?.toString() ??
                                  '';
                        return InkWell(
                          onTap: id.isEmpty
                              ? null
                              : () => setSheetState(() => selectedGiftId = id),
                          borderRadius: BorderRadius.circular(AmirRadius.md),
                          child: Container(
                            padding: const EdgeInsets.all(AmirSpace.sm),
                            decoration: BoxDecoration(
                              color: AmirColors.elevated,
                              borderRadius: BorderRadius.circular(
                                AmirRadius.md,
                              ),
                              border: Border.all(
                                color: selected
                                    ? AmirColors.gold
                                    : AmirColors.goldBorder,
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.card_giftcard_rounded,
                                  color: selected
                                      ? AmirColors.goldLight
                                      : AmirColors.rose,
                                ),
                                const SizedBox(height: AmirSpace.xs),
                                Text(
                                  name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(fontSize: 10),
                                ),
                                Text(
                                  '${gift['price'] ?? '—'} ${strings.coins}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AmirColors.muted,
                                    fontSize: 9,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: AmirSpace.md),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          strings.text(
                            'Gift quantity: 1 · balance checked by server',
                            'الكمية: 1 · يتحقق الخادم من الرصيد',
                          ),
                          style: const TextStyle(
                            color: AmirColors.muted,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      FilledButton(
                        onPressed: selectedGiftId == null || sending
                            ? null
                            : () async {
                                setSheetState(() => sending = true);
                                try {
                                  await createApiClient().post<void>(
                                    '/api/gifts/send',
                                    data: {
                                      'giftId': selectedGiftId,
                                      'receiverId': recipientId,
                                      'roomId': widget.roomId,
                                    },
                                  );
                                  if (!sheetContext.mounted) return;
                                  Navigator.pop(sheetContext);
                                  _showVoiceMessage(
                                    strings.text(
                                      'Gift sent and announced to the room.',
                                      'تم إرسال الهدية والإعلان عنها في الغرفة.',
                                    ),
                                  );
                                } on DioException {
                                  if (!sheetContext.mounted) return;
                                  setSheetState(() => sending = false);
                                  _showVoiceMessage(strings.unavailable);
                                }
                              },
                        child: sending
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(strings.text('Send gift', 'إهداء')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _showRoomTools(AppStrings strings) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AmirColors.surface,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AmirSpace.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                strings.text('Room tools', 'أدوات الغرفة'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AmirSpace.sm),
              ListTile(
                leading: const Icon(
                  Icons.music_note_rounded,
                  color: AmirColors.gold,
                ),
                title: Text(strings.musicQueue),
                subtitle: Text(
                  strings.text(
                    'Music playback is not connected to a shared room service.',
                    'تشغيل الموسيقى غير مرتبط بخدمة مشتركة للغرفة.',
                  ),
                ),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _scrollToRoomChat();
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.casino_outlined,
                  color: AmirColors.purple,
                ),
                title: Text(strings.text('Roll dice', 'إلقاء النرد')),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _requestRoomRoll(strings, luckyNumber: false);
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.numbers_rounded,
                  color: AmirColors.gold,
                ),
                title: Text(strings.text('Lucky number', 'رقم الحظ')),
                subtitle: Text(
                  strings.text(
                    'Choose a number from 1 to 999.',
                    'اختر رقماً من 1 إلى 999.',
                  ),
                ),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _requestRoomRoll(strings, luckyNumber: true);
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.auto_awesome_rounded,
                  color: AmirColors.gold,
                ),
                title: Text(strings.text('Lucky messages', 'رسائل الحظ')),
                subtitle: Text(
                  strings.text(
                    'Send a quick message to the room chat.',
                    'أرسل رسالة تفاعل سريعة إلى دردشة الغرفة.',
                  ),
                ),
                onTap: () {
                  Navigator.pop(sheetContext);
                  unawaited(_sendLuckyMessage(strings));
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.extension_rounded,
                  color: AmirColors.blue,
                ),
                title: Text(strings.games),
                onTap: () {
                  Navigator.pop(sheetContext);
                  context.push(
                    '/games?roomId=${Uri.encodeComponent(widget.roomId)}',
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _scrollToRoomChat() {
    final anchorContext = _roomChatAnchorKey.currentContext;
    if (anchorContext != null) {
      unawaited(
        Scrollable.ensureVisible(
          anchorContext,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        ),
      );
    }
  }

  DemoRoom _roomWithRemoteData() {
    final remote = _remoteRoomData!;
    final host = remote['host'] is Map
        ? Map<String, dynamic>.from(remote['host'] as Map)
        : <String, dynamic>{};
    final title = remote['title']?.toString() ?? '';
    final description = remote['description']?.toString() ?? '';
    return DemoRoom(
      id: remote['id']?.toString() ?? widget.roomId,
      titleEn: title,
      titleAr: title,
      category: remote['category']?.toString() ?? 'talk',
      hostId: host['id']?.toString() ?? '',
      listeners:
          (remote['_count'] is Map
                  ? (remote['_count'] as Map)['seats'] as num?
                  : null)
              ?.toInt() ??
          0,
      descriptionEn: description,
      descriptionAr: description,
      colors: const [Color(0xFF604B76), Color(0xFF24202F)],
      ownerHandle: host['handle']?.toString(),
      seatCount: (remote['seatCount'] as num?)?.toInt() ?? 15,
    );
  }

  DemoUser _hostWithRemoteData(DemoRoom room) {
    final host = _remoteRoomData!['host'];
    if (host is! Map) {
      return DemoUser(
        id: room.hostId,
        nameEn: '',
        nameAr: '',
        handle: '',
        initial: '?',
        color: const Color(0xFF9A6D83),
      );
    }
    final data = Map<String, dynamic>.from(host);
    final name = data['displayName']?.toString() ?? '';
    return DemoUser(
      id: data['id']?.toString() ?? room.hostId,
      nameEn: name,
      nameAr: name,
      handle: data['handle']?.toString() ?? '',
      initial: name.isEmpty ? '?' : name.substring(0, 1).toUpperCase(),
      color: const Color(0xFF9A6D83),
    );
  }

  String _voiceNotice(AppStrings strings) {
    if (_voiceError != null) return _voiceError!;
    if (_voiceUsingLocalFallback) return strings.voiceDemoNotice;
    if (!_liveKitConnected) {
      return strings.isArabic
          ? 'المقاعد من الخادم، لكن اتصال LiveKit غير متاح حالياً.'
          : 'Seats are server-backed; LiveKit audio is currently disconnected.';
    }
    return strings.isArabic
        ? 'الصوت متصل عبر LiveKit. النشر متاح لمن يجلس على مقعد غير مكتوم.'
        : 'LiveKit audio connected. Publishing requires an unmuted seat.';
  }

  Widget _liveKitDiagnosticsStrip(AppStrings strings) {
    final diagnostics = _voiceDiagnostics;
    final color = switch (diagnostics.connectionStatus) {
      RoomVoiceConnectionStatus.connected => const Color(0xFF4ADE80),
      RoomVoiceConnectionStatus.connecting ||
      RoomVoiceConnectionStatus.reconnecting => AmirColors.gold,
      RoomVoiceConnectionStatus.error => const Color(0xFFFF6B6B),
      RoomVoiceConnectionStatus.disconnected => AmirColors.muted,
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AmirSpace.md),
      decoration: BoxDecoration(
        color: AmirColors.surface,
        borderRadius: BorderRadius.circular(AmirRadius.md),
        border: Border.all(color: AmirColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                diagnostics.connectionStatus ==
                        RoomVoiceConnectionStatus.connected
                    ? Icons.graphic_eq
                    : diagnostics.connectionStatus ==
                          RoomVoiceConnectionStatus.error
                    ? Icons.error_outline
                    : Icons.wifi_tethering,
                size: 16,
                color: color,
              ),
              const SizedBox(width: AmirSpace.sm),
              Expanded(
                child: Text(
                  roomVoiceDiagnosticsSummary(
                    diagnostics,
                    isArabic: strings.isArabic,
                  ),
                  style: TextStyle(
                    color: color,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (diagnostics.error != null) ...[
            const SizedBox(height: AmirSpace.xs),
            Text(
              diagnostics.error!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Color(0xFFFF6B6B), fontSize: 11),
            ),
          ],
        ],
      ),
    );
  }

  void _addRoomMessage(ChatMessage message) {
    if (!mounted || _roomMessages.any((item) => item.id == message.id)) return;
    setState(() {
      _roomMessages.add(message);
      if (message.isLocal) _chatUsingLocalFallback = true;
    });
  }

  Future<void> _sendRoomMessage() async {
    final text = _chatController.text.trim();
    if (text.isEmpty) return;
    final strings = AppStrings.of(context);
    try {
      final message = _chatClient == null
          ? ChatMessage.local(
              body: text,
              senderName: _selfName(strings),
              conversationKey: 'room:${widget.roomId}:local',
            )
          : await _chatClient!.send(body: text, senderName: _selfName(strings));
      if (!mounted) return;
      _chatController.clear();
      _addRoomMessage(message);
    } on DioException {
      if (!mounted) return;
      _showRoomSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(strings.sendMessageFailed),
        ),
      );
    } on ArgumentError {
      if (!mounted) return;
      _showRoomSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(strings.sendMessageFailed),
        ),
      );
    }
  }

  String _selfName(AppStrings strings) =>
      _currentDisplayName?.trim().isNotEmpty == true
      ? _currentDisplayName!.trim()
      : strings.text('You', 'أنت');

  Widget _selfAvatar(double size) {
    final avatarUrl = _currentAvatarUrl;
    if (avatarUrl != null && avatarUrl.startsWith('https://')) {
      return CircleAvatar(
        radius: size / 2,
        backgroundImage: NetworkImage(avatarUrl),
      );
    }
    final dataUrl = _currentAvatarDataUrl;
    if (dataUrl != null && dataUrl.startsWith('data:')) {
      try {
        return CircleAvatar(
          radius: size / 2,
          backgroundImage: MemoryImage(base64Decode(dataUrl.split(',').last)),
        );
      } on FormatException {
        return _fallbackSelfAvatar(size);
      }
    }
    return _fallbackSelfAvatar(size);
  }

  Widget _fallbackSelfAvatar(double size) {
    final label = _currentDisplayName?.trim().isNotEmpty == true
        ? _currentDisplayName!.trim()
        : _currentHandle ?? 'A';
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: AmirColors.gold,
      child: Text(
        label.substring(0, 1).toUpperCase(),
        style: const TextStyle(
          color: AmirColors.background,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Future<void> _showSeatActions(int seatIndex, AppStrings strings) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AmirColors.surface,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AmirSpace.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${strings.seat} ${seatIndex + 1} · ${strings.seatOccupiedByYou}',
                style: Theme.of(sheetContext).textTheme.titleMedium,
              ),
              const SizedBox(height: AmirSpace.md),
              ListTile(
                leading: Icon(
                  _selfMuted ? Icons.mic_off_rounded : Icons.mic_rounded,
                  color: _selfMuted ? AmirColors.red : AmirColors.green,
                ),
                title: Text(
                  _selfMuted
                      ? strings.unmuteMicrophone
                      : strings.muteMicrophone,
                ),
                onTap: () {
                  Navigator.pop(sheetContext);
                  unawaited(_toggleVoiceMute());
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.event_seat_outlined,
                  color: AmirColors.muted,
                ),
                title: Text(strings.leaveSeat),
                onTap: () {
                  Navigator.pop(sheetContext);
                  unawaited(_leaveVoiceSeat());
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showManagement(DemoRoom room) async {
    final strings = AppStrings.of(context);
    final accountsFile = File(
      '/data/user/0/com.amirchat.mobile/files/amir_chat_accounts.json',
    );
    final roomsFile = File(
      '/data/user/0/com.amirchat.mobile/files/amir_chat_rooms.json',
    );
    Map<String, dynamic> accounts = {};
    if (await accountsFile.exists()) {
      accounts = Map<String, dynamic>.from(
        jsonDecode(await accountsFile.readAsString()) as Map,
      );
    }
    final isOwner = _currentHandle == room.ownerHandle;
    if (!mounted) return;
    var managementDialogOpen = true;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => PopScope<void>(
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) managementDialogOpen = false;
        },
        child: StatefulBuilder(
          builder: (context, setDialogState) {
            final level = room.level;
            final seatCount = level >= 20 ? 25 : (level >= 10 ? 20 : 15);
            return AlertDialog(
              title: Text(
                '${strings.roomManagement} · ${strings.level} $level',
              ),
              content: SizedBox(
                width: 420,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${strings.seats}: $seatCount · ${strings.capacity}: 250',
                      ),
                      const SizedBox(height: 12),
                      Text('${strings.text('Stars', 'النجوم')}: ${room.stars}'),
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        onPressed: () async {
                          final nextStars = room.stars + 10;
                          final nextLevel = nextStars >= 200
                              ? 20
                              : (nextStars >= 100 ? 10 : 0);
                          final updated = _updatedRoom(
                            room,
                            stars: nextStars,
                            level: nextLevel,
                            seatCount: nextLevel >= 20
                                ? 25
                                : (nextLevel >= 10 ? 20 : 15),
                          );
                          await _replaceRoom(updated, roomsFile);
                          if (!dialogContext.mounted || !managementDialogOpen) {
                            return;
                          }
                          setDialogState(() {});
                          if (!mounted) return;
                          setState(() {});
                        },
                        icon: const Icon(Icons.star_rounded),
                        label: Text(strings.addStars),
                      ),
                      const Divider(),
                      for (final entry in accounts.entries)
                        ListTile(
                          title: Text(entry.key),
                          subtitle: Text(
                            entry.value is Map && entry.value['premium'] == true
                                ? strings.premiumMember
                                : strings.member,
                          ),
                          trailing: isOwner
                              ? Wrap(
                                  spacing: 4,
                                  children: [
                                    IconButton(
                                      tooltip: 'Admin',
                                      onPressed: () async {
                                        final admins = List<String>.from(
                                          room.adminHandles,
                                        );
                                        if (admins.contains(entry.key)) {
                                          admins.remove(entry.key);
                                        } else {
                                          admins.add(entry.key);
                                        }
                                        final updated = _updatedRoom(
                                          room,
                                          adminHandles: admins,
                                        );
                                        await _replaceRoom(updated, roomsFile);
                                        if (!dialogContext.mounted ||
                                            !managementDialogOpen) {
                                          return;
                                        }
                                        setDialogState(() {});
                                        if (mounted) setState(() {});
                                      },
                                      icon: Icon(
                                        room.adminHandles.contains(entry.key)
                                            ? Icons.admin_panel_settings
                                            : Icons.person_add_alt_1,
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: strings.togglePremium,
                                      onPressed: () async {
                                        final value = entry.value as Map;
                                        value['premium'] =
                                            value['premium'] != true;
                                        accounts[entry.key] = value;
                                        await accountsFile.writeAsString(
                                          jsonEncode(accounts),
                                        );
                                        if (dialogContext.mounted &&
                                            managementDialogOpen) {
                                          setDialogState(() {});
                                        }
                                      },
                                      icon: const Icon(Icons.workspace_premium),
                                    ),
                                    IconButton(
                                      tooltip: strings.removeMember,
                                      onPressed: () async {
                                        final members = List<String>.from(
                                          room.memberHandles,
                                        )..remove(entry.key);
                                        final updated = _updatedRoom(
                                          room,
                                          memberHandles: members,
                                        );
                                        await _replaceRoom(updated, roomsFile);
                                        if (!dialogContext.mounted ||
                                            !managementDialogOpen) {
                                          return;
                                        }
                                        setDialogState(() {});
                                        if (mounted) setState(() {});
                                      },
                                      icon: const Icon(Icons.person_remove),
                                    ),
                                  ],
                                )
                              : null,
                        ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    managementDialogOpen = false;
                    Navigator.pop(dialogContext);
                  },
                  child: Text(strings.close),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  DemoRoom _updatedRoom(
    DemoRoom room, {
    int? stars,
    int? level,
    int? seatCount,
    List<String>? adminHandles,
    List<String>? memberHandles,
  }) {
    return DemoRoom(
      id: room.id,
      titleEn: room.titleEn,
      titleAr: room.titleAr,
      category: room.category,
      hostId: room.hostId,
      listeners: room.listeners,
      descriptionEn: room.descriptionEn,
      descriptionAr: room.descriptionAr,
      colors: room.colors,
      coverBase64: room.coverBase64,
      ownerHandle: room.ownerHandle,
      adminHandles: adminHandles ?? room.adminHandles,
      memberHandles: memberHandles ?? room.memberHandles,
      stars: stars ?? room.stars,
      level: level ?? room.level,
      capacity: room.capacity,
      seatCount: seatCount ?? room.seatCount,
    );
  }

  Future<void> _replaceRoom(DemoRoom room, File roomsFile) async {
    final index = LocalDemoData.rooms.indexWhere((item) => item.id == room.id);
    if (index >= 0) LocalDemoData.rooms[index] = room;
    if (!await roomsFile.exists()) return;
    final list = jsonDecode(await roomsFile.readAsString()) as List;
    final saved = list.map((raw) {
      if (raw is Map && raw['id'] == room.id) {
        return {
          'id': room.id,
          'title': room.titleEn,
          'description': room.descriptionEn,
          'category': room.category,
          'coverBase64': room.coverBase64,
          'ownerHandle': room.ownerHandle,
          'adminHandles': room.adminHandles,
          'memberHandles': room.memberHandles,
          'stars': room.stars,
          'level': room.level,
          'seatCount': room.seatCount,
          'capacity': room.capacity,
        };
      }
      return raw;
    }).toList();
    await roomsFile.writeAsString(jsonEncode(saved));
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    if (_remoteRoomData == null) {
      return _withRoomMessenger(
        Scaffold(
          appBar: AppBar(
            leading: IconButton(
              tooltip: strings.text('Room options', 'خيارات الغرفة'),
              onPressed: _showExitOptions,
              icon: const Icon(Icons.close_rounded),
            ),
            title: const BrandMark(compact: true),
          ),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(AmirSpace.xl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_roomLoading) const CircularProgressIndicator(),
                  if (_roomLoading) const SizedBox(height: AmirSpace.lg),
                  Text(
                    _roomLoading
                        ? strings.text(
                            'Loading room from server…',
                            'جارٍ تحميل الغرفة من الخادم…',
                          )
                        : _roomLoadError != null
                        ? strings.text(
                            'This room could not be loaded from the server. Sign in with a server account and check the network connection.',
                            'تعذر تحميل الغرفة من الخادم. سجّل الدخول بحساب خادم وتحقق من اتصال الشبكة.',
                          )
                        : strings.text(
                            'Room unavailable.',
                            'الغرفة غير متاحة.',
                          ),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AmirColors.muted),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    final room = _roomWithRemoteData();
    final canManage =
        _currentHandle != null &&
        (_currentHandle == room.ownerHandle ||
            room.adminHandles.contains(_currentHandle));
    final host = _hostWithRemoteData(room);
    return _withRoomMessenger(
      Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: strings.text('Room options', 'خيارات الغرفة'),
            onPressed: _showExitOptions,
            icon: const Icon(Icons.close_rounded),
          ),
          title: const BrandMark(compact: true),
          actions: [
            IconButton(
              tooltip: strings.text('Share room', 'مشاركة الغرفة'),
              onPressed: () => context.push('/room/${widget.roomId}/share'),
              icon: const Icon(Icons.share_outlined),
            ),
            if (canManage)
              IconButton(
                tooltip: strings.manageRoom,
                onPressed: () => _showManagement(room),
                icon: const Icon(Icons.admin_panel_settings_outlined),
              ),
            const SizedBox(width: AmirSpace.lg),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: ListView(
                padding: const EdgeInsets.all(AmirSpace.lg),
                children: [
                  _liveKitDiagnosticsStrip(strings),
                  if (_latestGiftAnnouncement != null) ...[
                    const SizedBox(height: AmirSpace.md),
                    SurfacePanel(
                      child: Row(
                        children: [
                          const Icon(
                            Icons.card_giftcard_rounded,
                            color: AmirColors.gold,
                          ),
                          const SizedBox(width: AmirSpace.md),
                          Expanded(
                            child: Text(
                              _latestGiftAnnouncement!,
                              style: const TextStyle(
                                color: AmirColors.goldLight,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: AmirSpace.md),
                  Container(
                    padding: const EdgeInsets.all(AmirSpace.xl),
                    decoration: BoxDecoration(
                      image: room.coverBase64 == null
                          ? null
                          : DecorationImage(
                              image: MemoryImage(
                                base64Decode(room.coverBase64!.split(',').last),
                              ),
                              fit: BoxFit.cover,
                              colorFilter: const ColorFilter.mode(
                                Color(0x99000000),
                                BlendMode.darken,
                              ),
                            ),
                      gradient: room.coverBase64 == null
                          ? LinearGradient(
                              colors: [...room.colors, AmirColors.surface],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            )
                          : null,
                      borderRadius: BorderRadius.circular(AmirRadius.lg),
                      border: Border.all(color: AmirColors.line),
                      boxShadow: const [AmirElevation.card],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: AmirSpace.sm,
                          runSpacing: AmirSpace.sm,
                          children: [
                            const Icon(
                              Icons.circle,
                              size: 8,
                              color: AmirColors.orange,
                            ),
                            const SizedBox(width: 7),
                            Text(
                              strings.live,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(width: AmirSpace.md),
                            const Icon(
                              Icons.people_alt_outlined,
                              size: 16,
                              color: AmirColors.muted,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              '${room.listeners} ${strings.seats}',
                              style: const TextStyle(
                                color: AmirColors.muted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AmirSpace.xl),
                        Text(
                          room.title(strings.isArabic),
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: AmirSpace.xs),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            'ID: ${room.id}',
                            style: const TextStyle(
                              color: AmirColors.muted,
                              fontSize: 11,
                            ),
                          ),
                        ),
                        const SizedBox(height: AmirSpace.lg),
                        Row(
                          children: [
                            DemoAvatar(user: host, size: 42, showStatus: true),
                            const SizedBox(width: AmirSpace.md),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  host.name(strings.isArabic),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  strings.hostLabel,
                                  style: const TextStyle(
                                    color: AmirColors.muted,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AmirSpace.xl),
                  SectionHeading(strings.seats),
                  SurfacePanel(
                    child: Column(
                      children: [
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 4,
                                mainAxisSpacing: 16,
                                crossAxisSpacing: 12,
                                childAspectRatio: .52,
                              ),
                          itemCount: room.seatCount,
                          itemBuilder: (context, index) {
                            RoomVoiceSeat? serverSeat;
                            for (final seat in _voiceSeats) {
                              if (seat.seatIndex == index) {
                                serverSeat = seat;
                                break;
                              }
                            }
                            final serverBacked = _voiceClient != null;
                            final isSelfSeat =
                                serverSeat?.userId == _currentUserId;
                            final isOccupied = serverSeat != null;
                            final isSelected = isSelfSeat;
                            return SizedBox(
                              width: 62,
                              child: InkWell(
                                onTap: _seatActionInProgress
                                    ? null
                                    : isSelfSeat
                                    ? () => _showSeatActions(index, strings)
                                    : isOccupied
                                    ? null
                                    : serverBacked
                                    ? () => unawaited(_joinVoiceSeat(index))
                                    : null,
                                borderRadius: BorderRadius.circular(
                                  AmirRadius.sm,
                                ),
                                child: Column(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(3),
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: isSelected
                                              ? AmirColors.gold
                                              : (isOccupied
                                                    ? AmirColors.orange
                                                    : AmirColors.line),
                                          width: isSelected ? 2 : 1,
                                        ),
                                        boxShadow: isSelected
                                            ? const [AmirElevation.glow]
                                            : null,
                                      ),
                                      child: isSelfSeat
                                          ? _selfAvatar(58)
                                          : serverSeat != null
                                          ? CircleAvatar(
                                              radius: 29,
                                              backgroundColor:
                                                  AmirColors.surface,
                                              child: Text(
                                                serverSeat.displayName.isEmpty
                                                    ? 'U'
                                                    : serverSeat.displayName
                                                          .substring(0, 1)
                                                          .toUpperCase(),
                                                style: const TextStyle(
                                                  color: AmirColors.gold,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            )
                                          : GlowingVoiceSeat(
                                              letter: '+',
                                              size: 58,
                                              isSpeaking: isSelected,
                                            ),
                                    ),
                                    const SizedBox(height: AmirSpace.xs),
                                    Text(
                                      '${strings.seat} ${index + 1}',
                                      style: const TextStyle(
                                        fontSize: 10,
                                        color: AmirColors.muted,
                                      ),
                                    ),
                                    if (serverSeat != null)
                                      Icon(
                                        serverSeat.isMuted
                                            ? Icons.mic_off_rounded
                                            : Icons.mic_rounded,
                                        size: 13,
                                        color: serverSeat.isMuted
                                            ? AmirColors.red
                                            : AmirColors.green,
                                      )
                                    else
                                      const SizedBox(height: 13),
                                    Text(
                                      isSelfSeat
                                          ? _selfName(strings)
                                          : serverSeat != null
                                          ? (serverSeat.handle ??
                                                serverSeat.displayName)
                                          : (isSelected
                                                ? strings.selected
                                                : strings.availableSeat),
                                      textDirection: serverSeat?.handle == null
                                          ? null
                                          : TextDirection.ltr,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 9,
                                        color: isSelfSeat || isSelected
                                            ? AmirColors.gold
                                            : AmirColors.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: AmirSpace.lg),
                        Text(
                          _voiceNotice(strings),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AmirColors.muted,
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AmirSpace.xl),
                  SizedBox(key: _roomChatAnchorKey, height: 0),
                  SectionHeading(strings.roomChat),
                  SurfacePanel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          _chatUsingLocalFallback
                              ? strings.localRoomChatNotice
                              : (_chatSocketConnected
                                    ? strings.chatServerConnected
                                    : strings.chatServerDisconnected),
                          style: const TextStyle(
                            color: AmirColors.muted,
                            fontSize: 11,
                          ),
                        ),
                        const SizedBox(height: AmirSpace.sm),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(AmirSpace.sm),
                          decoration: BoxDecoration(
                            color: AmirColors.gold.withValues(alpha: .08),
                            borderRadius: BorderRadius.circular(AmirRadius.sm),
                          ),
                          child: Text(
                            strings.text(
                              'Welcome to the room. Keep the conversation respectful.',
                              'أهلاً بك في الغرفة. نرجو الحفاظ على احترام الجميع.',
                            ),
                            style: const TextStyle(
                              color: AmirColors.goldLight,
                              fontSize: 11,
                            ),
                          ),
                        ),
                        const SizedBox(height: AmirSpace.sm),
                        SizedBox(
                          height: 180,
                          child: ListView.builder(
                            reverse: true,
                            itemCount: _roomMessages.length,
                            itemBuilder: (context, index) {
                              final message =
                                  _roomMessages[_roomMessages.length -
                                      1 -
                                      index];
                              return Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: message.isLocal
                                      ? AmirColors.gold.withValues(alpha: .08)
                                      : AmirColors.surface,
                                  borderRadius: BorderRadius.circular(
                                    AmirRadius.sm,
                                  ),
                                  border: Border.all(
                                    color: message.isLocal
                                        ? AmirColors.gold.withValues(alpha: .25)
                                        : AmirColors.line,
                                  ),
                                ),
                                child: Text(
                                  '${message.senderName}: ${message.body}',
                                  style: const TextStyle(
                                    color: AmirColors.text,
                                    fontSize: 12,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: AmirSpace.sm),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _chatController,
                                onSubmitted: (_) => _sendRoomMessage(),
                                decoration: InputDecoration(
                                  hintText: strings.roomMessageHint,
                                  isDense: true,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: strings.send,
                              onPressed: _sendRoomMessage,
                              icon: const Icon(
                                Icons.send_rounded,
                                color: AmirColors.gold,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AmirSpace.xl),
                  SectionHeading(
                    '${strings.musicQueue} (${_songs.length}/150)',
                  ),
                  SurfacePanel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_songs.isEmpty)
                          Text(
                            strings.noSongs,
                            style: const TextStyle(color: AmirColors.muted),
                          )
                        else
                          ..._songs
                              .take(150)
                              .map(
                                (song) => ListTile(
                                  dense: true,
                                  leading: const Icon(Icons.music_note_rounded),
                                  title: Text(song),
                                ),
                              ),
                        const SizedBox(height: AmirSpace.sm),
                        OutlinedButton.icon(
                          onPressed: _songs.length >= 150
                              ? null
                              : () async {
                                  var songName = '';
                                  final song = await showDialog<String>(
                                    context: context,
                                    builder: (dialogContext) => AlertDialog(
                                      title: Text(strings.addSong),
                                      content: TextField(
                                        onChanged: (value) => songName = value,
                                        decoration: InputDecoration(
                                          hintText: strings.songName,
                                        ),
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(dialogContext),
                                          child: Text(strings.cancel),
                                        ),
                                        FilledButton(
                                          onPressed: () => Navigator.pop(
                                            dialogContext,
                                            songName.trim(),
                                          ),
                                          child: Text(strings.addSong),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (!mounted) return;
                                  if (song != null && song.isNotEmpty) {
                                    setState(() => _songs.add(song));
                                  }
                                },
                          icon: const Icon(Icons.add_rounded),
                          label: Text(strings.addSong),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AmirSpace.xl),
                  SectionHeading(strings.roomInfo),
                  SurfacePanel(
                    child: Text(
                      room.description(strings.isArabic),
                      style: const TextStyle(
                        color: AmirColors.muted,
                        height: 1.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: AmirSpace.xl),
                  Wrap(
                    spacing: AmirSpace.md,
                    runSpacing: AmirSpace.md,
                    children: [
                      SecondaryActionButton(
                        label: strings.games,
                        icon: Icons.extension_rounded,
                        onPressed: () => context.push(
                          '/games?roomId=${Uri.encodeComponent(widget.roomId)}',
                        ),
                      ),
                      SecondaryActionButton(
                        label: strings.giftPreview,
                        icon: Icons.card_giftcard_rounded,
                        onPressed: () => context.push('/gifts'),
                      ),
                    ],
                  ),
                  const SizedBox(height: AmirSpace.xl),
                ],
              ),
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AmirSpace.lg,
              AmirSpace.sm,
              AmirSpace.lg,
              AmirSpace.md,
            ),
            child: Row(
              children: [
                IconButton(
                  tooltip: strings.text('Send a gift', 'إرسال هدية'),
                  onPressed: _showRoomGiftSheet,
                  icon: const Icon(
                    Icons.card_giftcard_rounded,
                    color: AmirColors.gold,
                  ),
                ),
                Expanded(
                  child: TextField(
                    controller: _chatController,
                    onSubmitted: (_) => _sendRoomMessage(),
                    textInputAction: TextInputAction.send,
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: strings.text('Say hello...', 'قل مرحباً...'),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: AmirSpace.md,
                        vertical: AmirSpace.md,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AmirSpace.sm),
                IconButton(
                  tooltip: _selfSeatIndex == null
                      ? strings.takeSeatToUseMic
                      : _selfMuted
                      ? strings.unmuteMicrophone
                      : strings.muteMicrophone,
                  onPressed: _selfSeatIndex == null || _seatActionInProgress
                      ? null
                      : () => unawaited(_toggleVoiceMute()),
                  icon: Icon(
                    _selfSeatIndex == null || _selfMuted
                        ? Icons.mic_off_rounded
                        : Icons.mic_rounded,
                    color: _selfSeatIndex != null && !_selfMuted
                        ? AmirColors.green
                        : null,
                  ),
                ),
                IconButton(
                  tooltip: strings.text(
                    'Speaker output is managed by LiveKit',
                    'يدير LiveKit إخراج الصوت',
                  ),
                  onPressed: null,
                  icon: const Icon(Icons.volume_up_rounded),
                ),
                IconButton(
                  tooltip: strings.text('Room tools', 'أدوات الغرفة'),
                  onPressed: () => _showRoomTools(strings),
                  icon: const Icon(Icons.more_vert_rounded),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RoomExitAction extends StatelessWidget {
  const _RoomExitAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(AmirRadius.lg),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AmirSpace.sm),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Material(
                color: AmirColors.surface,
                shape: CircleBorder(
                  side: BorderSide(
                    color: danger ? AmirColors.red : AmirColors.gold,
                    width: 2,
                  ),
                ),
                elevation: 12,
                shadowColor: AmirColors.goldGlowShadow,
                child: SizedBox(
                  width: 72,
                  height: 72,
                  child: Icon(
                    icon,
                    color: danger ? AmirColors.red : AmirColors.goldLight,
                    size: 30,
                  ),
                ),
              ),
              const SizedBox(height: AmirSpace.sm),
              Text(
                label,
                style: TextStyle(
                  color: danger ? AmirColors.red : AmirColors.goldLight,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
