import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../../core/data/dio_client.dart';
import '../../../core/auth/session_storage.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/theme/design_tokens.dart';
import '../data/messaging_client.dart';

class SupportChatPage extends StatefulWidget {
  const SupportChatPage({super.key, this.peerId, this.peerName});

  final String? peerId;
  final String? peerName;

  bool get isDirect => peerId != null;

  @override
  State<SupportChatPage> createState() => _SupportChatPageState();
}

class _SupportChatPageState extends State<SupportChatPage> {
  final TextEditingController _controller = TextEditingController();
  final List<ChatMessage> _messages = [];
  MessagingClient? _client;
  bool _usingLocalFallback = true;
  bool _socketConnected = false;
  bool _sending = false;
  String? _currentUserId;
  String? _connectionError;

  @override
  void initState() {
    super.initState();
    _connect();
  }

  @override
  void dispose() {
    _controller.dispose();
    _client?.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    final token = await SessionStorage().readToken();
    if (!mounted) return;
    if (token == null) {
      if (widget.isDirect) {
        setState(
          () => _connectionError = AppStrings.of(context).walletSignInRequired,
        );
      }
      return;
    }
    final direct = widget.isDirect;
    if (direct) {
      try {
        final userResponse = await createApiClient().get<Map<String, dynamic>>(
          '/api/auth/me',
          options: Options(headers: {'Authorization': 'Bearer $token'}),
        );
        _currentUserId = userResponse.data?['id']?.toString();
      } on DioException {
        if (mounted) {
          setState(() => _connectionError = AppStrings.of(context).unavailable);
        }
        return;
      }
    }
    final client = MessagingClient(
      token: token,
      conversation: direct ? ChatConversation.direct : ChatConversation.support,
      peerId: widget.peerId,
    );
    _client = client;
    try {
      final history = await client.connect(
        onMessage: _addMessage,
        onConnectionChanged: (connected) {
          if (mounted) {
            setState(() {
              _socketConnected = connected;
              if (!connected) _usingLocalFallback = true;
            });
          }
        },
      );
      if (!mounted) return;
      setState(() {
        _usingLocalFallback = history.isLocalFallback;
        _replaceMessages(history.messages);
      });
    } on DioException {
      if (mounted) {
        setState(() {
          _usingLocalFallback = true;
          _connectionError = AppStrings.of(context).text(
            'Private messages require an accepted friendship and no active block.',
            'تتطلب الرسائل الخاصة صداقة مقبولة وعدم وجود حظر.',
          );
        });
      }
    } on FormatException {
      if (mounted) setState(() => _usingLocalFallback = true);
    }
  }

  void _replaceMessages(List<ChatMessage> incoming) {
    _messages
      ..clear()
      ..addAll(incoming);
  }

  void _addMessage(ChatMessage message) {
    if (!mounted || _messages.any((item) => item.id == message.id)) return;
    setState(() {
      _messages.add(message);
      if (message.isLocal) _usingLocalFallback = true;
    });
  }

  Future<void> _send() async {
    if (widget.isDirect && (_client == null || _connectionError != null)) {
      return;
    }
    final content = _controller.text.trim();
    if (content.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final message = _client == null
          ? ChatMessage.local(
              body: content,
              senderName: AppStrings.of(context).text('You', 'أنت'),
              conversationKey: 'support:local',
            )
          : await _client!.send(
              body: content,
              senderName: AppStrings.of(context).text('You', 'أنت'),
            );
      if (!mounted) return;
      _controller.clear();
      _addMessage(message);
      if (message.isLocal) {
        setState(() => _usingLocalFallback = true);
      }
    } on DioException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppStrings.of(context).sendMessageFailed)),
      );
    } on ArgumentError {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppStrings.of(context).sendMessageFailed)),
      );
    } on StateError {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _connectionError ?? AppStrings.of(context).sendMessageFailed,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final visibleMessages = _messages.isEmpty
        ? [
            ChatMessage(
              id: 'welcome',
              conversationId: 'support',
              senderId: 'support',
              senderName: strings.supportTeam,
              body: strings.supportWelcome,
              createdAt: DateTime.now(),
              isLocal: true,
            ),
          ]
        : _messages;
    final notice =
        _connectionError ??
        (_usingLocalFallback
            ? strings.localChatNotice
            : (_socketConnected
                  ? strings.chatServerConnected
                  : strings.chatServerDisconnected));
    return Scaffold(
      appBar: AppBar(
        leading: const BackButton(),
        title: Text(widget.peerName ?? strings.supportTeam),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(
                AmirSpace.lg,
                AmirSpace.md,
                AmirSpace.lg,
                0,
              ),
              padding: const EdgeInsets.all(AmirSpace.md),
              decoration: BoxDecoration(
                color: AmirColors.gold.withValues(alpha: .08),
                borderRadius: BorderRadius.circular(AmirRadius.sm),
                border: Border.all(
                  color: AmirColors.gold.withValues(alpha: .24),
                ),
              ),
              child: Text(
                notice,
                style: const TextStyle(
                  color: AmirColors.muted,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.all(AmirSpace.lg),
                itemCount: visibleMessages.length,
                itemBuilder: (context, index) {
                  final message = visibleMessages[index];
                  final outgoing = widget.isDirect
                      ? message.senderId == _currentUserId ||
                            message.senderId == 'local'
                      : message.senderId != 'support';
                  return Align(
                    alignment: outgoing
                        ? AlignmentDirectional.centerEnd
                        : AlignmentDirectional.centerStart,
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 320),
                      margin: const EdgeInsets.only(bottom: AmirSpace.md),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AmirSpace.lg,
                        vertical: AmirSpace.md,
                      ),
                      decoration: BoxDecoration(
                        color: outgoing
                            ? AmirColors.gold.withValues(alpha: .15)
                            : AmirColors.surface,
                        border: Border.all(
                          color: outgoing
                              ? AmirColors.gold.withValues(alpha: .3)
                              : AmirColors.line,
                        ),
                        borderRadius: BorderRadius.circular(AmirRadius.md),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(message.body),
                          const SizedBox(height: AmirSpace.xs),
                          Text(
                            '${message.createdAt.toLocal().hour.toString().padLeft(2, '0')}:${message.createdAt.toLocal().minute.toString().padLeft(2, '0')}',
                            textDirection: TextDirection.ltr,
                            style: const TextStyle(
                              color: AmirColors.muted,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AmirSpace.md,
                AmirSpace.sm,
                AmirSpace.md,
                AmirSpace.md,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                        hintText: strings.messageHint,
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: AmirSpace.sm),
                  IconButton.filled(
                    tooltip: strings.send,
                    onPressed:
                        _sending ||
                            (widget.isDirect &&
                                (_client == null || _connectionError != null))
                        ? null
                        : _send,
                    icon: _sending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
