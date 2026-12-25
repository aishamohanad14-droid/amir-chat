import 'package:livekit_client/livekit_client.dart' as livekit;

import 'livekit_client_initializer.dart';
import 'room_voice_client.dart';

class LiveKitRoomVoiceTransport implements RoomVoiceTransport {
  livekit.Room? _room;
  Future<void> Function()? _disposeRoomListener;
  void Function(RoomVoiceDiagnostics diagnostics)? _onDiagnosticsChanged;
  RoomVoiceDiagnostics _diagnostics = const RoomVoiceDiagnostics();
  int _outgoingAudioTracks = 0;
  int _incomingAudioTracks = 0;

  @override
  bool get isConnected =>
      _room?.connectionState == livekit.ConnectionState.connected;

  @override
  RoomVoiceDiagnostics get diagnostics => _diagnostics;

  @override
  Future<void> connect(
    String url,
    String token, {
    required bool canPublish,
    void Function(RoomVoiceDiagnostics diagnostics)? onDiagnosticsChanged,
  }) async {
    _onDiagnosticsChanged = onDiagnosticsChanged;
    await disconnect();
    _updateDiagnostics(
      status: RoomVoiceConnectionStatus.connecting,
      outgoingAudioTracks: 0,
      incomingAudioTracks: 0,
      clearError: true,
    );
    livekit.Room? room;
    try {
      await liveKitClientInitializer.initialize();
      room = livekit.Room();
      _room = room;
      final listener = room.createListener()
        ..on<livekit.RoomConnectedEvent>((_) {
          _updateDiagnostics(
            status: RoomVoiceConnectionStatus.connected,
            clearError: true,
          );
        })
        ..on<livekit.RoomReconnectingEvent>((_) {
          _updateDiagnostics(
            status: RoomVoiceConnectionStatus.reconnecting,
            outgoingAudioTracks: 0,
            incomingAudioTracks: 0,
          );
        })
        ..on<livekit.RoomResumingEvent>((_) {
          _updateDiagnostics(status: RoomVoiceConnectionStatus.reconnecting);
        })
        ..on<livekit.RoomReconnectedEvent>((_) {
          _updateDiagnostics(
            status: RoomVoiceConnectionStatus.connected,
            clearError: true,
          );
        })
        ..on<livekit.RoomDisconnectedEvent>((_) {
          _updateDiagnostics(
            status: RoomVoiceConnectionStatus.disconnected,
            outgoingAudioTracks: 0,
            incomingAudioTracks: 0,
            clearError: true,
          );
        })
        ..on<livekit.LocalTrackPublishedEvent>((event) {
          if (event.publication.kind == livekit.TrackType.AUDIO) {
            _updateDiagnostics(outgoingAudioTracks: _outgoingAudioTracks + 1);
          }
        })
        ..on<livekit.LocalTrackUnpublishedEvent>((event) {
          if (event.publication.kind == livekit.TrackType.AUDIO) {
            _updateDiagnostics(
              outgoingAudioTracks: _decrement(_outgoingAudioTracks),
            );
          }
        })
        ..on<livekit.TrackSubscribedEvent>((event) {
          if (event.publication.kind == livekit.TrackType.AUDIO) {
            _updateDiagnostics(incomingAudioTracks: _incomingAudioTracks + 1);
          }
        })
        ..on<livekit.TrackUnsubscribedEvent>((event) {
          if (event.publication.kind == livekit.TrackType.AUDIO) {
            _updateDiagnostics(
              incomingAudioTracks: _decrement(_incomingAudioTracks),
            );
          }
        })
        ..on<livekit.TrackSubscriptionExceptionEvent>((event) {
          _updateDiagnostics(
            error: 'Audio track subscription failed: ${event.reason}',
          );
        });
      _disposeRoomListener = listener.dispose;
      await livekit.AudioManager.instance.setSpeakerOutputPreferred(true);
      await room.connect(
        url,
        token,
        connectOptions: const livekit.ConnectOptions(
          autoSubscribe: true,
          rtcConfiguration: livekit.RTCConfiguration(
            iceTransportPolicy: livekit.RTCIceTransportPolicy.all,
          ),
        ),
      );
      if (canPublish) {
        await room.localParticipant?.setMicrophoneEnabled(true);
      }
    } catch (error) {
      final disposeListener = _disposeRoomListener;
      _disposeRoomListener = null;
      if (disposeListener != null) await disposeListener();
      _room = null;
      if (room != null) {
        await room.disconnect();
        await room.dispose();
      }
      _updateDiagnostics(
        status: RoomVoiceConnectionStatus.error,
        outgoingAudioTracks: 0,
        incomingAudioTracks: 0,
        error: error.toString(),
      );
      rethrow;
    }
  }

  @override
  Future<void> disconnect() async {
    final room = _room;
    _room = null;
    final disposeListener = _disposeRoomListener;
    _disposeRoomListener = null;
    if (disposeListener != null) await disposeListener();
    if (room != null) {
      await room.disconnect();
      await room.dispose();
    }
    _outgoingAudioTracks = 0;
    _incomingAudioTracks = 0;
    _updateDiagnostics(
      status: RoomVoiceConnectionStatus.disconnected,
      outgoingAudioTracks: 0,
      incomingAudioTracks: 0,
      clearError: true,
    );
  }

  @override
  Future<void> dispose() => disconnect();

  int _decrement(int count) => count > 0 ? count - 1 : 0;

  void _updateDiagnostics({
    RoomVoiceConnectionStatus? status,
    int? outgoingAudioTracks,
    int? incomingAudioTracks,
    String? error,
    bool clearError = false,
  }) {
    _outgoingAudioTracks = outgoingAudioTracks ?? _outgoingAudioTracks;
    _incomingAudioTracks = incomingAudioTracks ?? _incomingAudioTracks;
    _diagnostics = RoomVoiceDiagnostics(
      connectionStatus: status ?? _diagnostics.connectionStatus,
      outgoingAudioTracks: _outgoingAudioTracks,
      incomingAudioTracks: _incomingAudioTracks,
      error: clearError ? null : error ?? _diagnostics.error,
    );
    _onDiagnosticsChanged?.call(_diagnostics);
  }
}
