import 'package:flutter/material.dart';
import '../../core/localization/app_strings.dart';
import '../../core/router/app_router.dart';
import '../../core/state/active_room_overlay.dart';
import '../../core/theme/design_tokens.dart';

class FloatingRoomOverlay extends StatefulWidget {
  const FloatingRoomOverlay({required this.child, super.key});

  final Widget child;

  @override
  State<FloatingRoomOverlay> createState() => _FloatingRoomOverlayState();
}

class _FloatingRoomOverlayState extends State<FloatingRoomOverlay> {
  Offset? _position;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final strings = AppStrings.of(context);
      final width = constraints.maxWidth;
      final height = constraints.maxHeight;
      final left = (_position?.dx ?? width - 84).clamp(8.0, width - 76);
      final top = (_position?.dy ?? height - 190).clamp(8.0, height - 90);
      return Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          AnimatedBuilder(
            animation: activeRoomOverlay,
            builder: (context, _) {
              final roomId = activeRoomOverlay.roomId;
              if (!activeRoomOverlay.isMinimized || roomId == null) {
                return const SizedBox.shrink();
              }
              final title = activeRoomOverlay.roomTitle ?? '';
              return Positioned(
                left: left,
                top: top,
                child: SizedBox(
                  width: 72,
                  height: 72,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        child: Semantics(
                          button: true,
                          label: strings.text(
                            'Return to room',
                            'العودة للغرفة',
                          ),
                          child: GestureDetector(
                            key: const ValueKey('floating-room-restore'),
                            onTap: () {
                              activeRoomOverlay.restore();
                              appRouter.go(
                                '/rooms/room/${Uri.encodeComponent(roomId)}',
                              );
                            },
                            onPanUpdate: (details) {
                              setState(() {
                                _position = Offset(
                                  (left + details.delta.dx)
                                      .clamp(8.0, width - 76)
                                      .toDouble(),
                                  (top + details.delta.dy)
                                      .clamp(8.0, height - 90)
                                      .toDouble(),
                                );
                              });
                            },
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: AmirColors.goldGradient,
                                border: Border.all(
                                  color: AmirColors.goldLight,
                                  width: 2,
                                ),
                                boxShadow: const [AmirElevation.glow],
                              ),
                              child: Center(
                                child: title.isEmpty
                                    ? const Icon(
                                        Icons.graphic_eq_rounded,
                                        color: AmirColors.background,
                                        size: 30,
                                      )
                                    : Text(
                                        title.substring(0, 1).toUpperCase(),
                                        style: const TextStyle(
                                          color: AmirColors.background,
                                          fontWeight: FontWeight.w900,
                                          fontSize: 24,
                                        ),
                                      ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: -3,
                        right: -3,
                        child: Semantics(
                          button: true,
                          label: strings.text('Close room', 'إغلاق الغرفة'),
                          child: Material(
                            color: AmirColors.background,
                            shape: const CircleBorder(
                              side: BorderSide(color: AmirColors.gold),
                            ),
                            child: InkWell(
                              key: const ValueKey('floating-room-close'),
                              customBorder: const CircleBorder(),
                              onTap: () async {
                                final closeRoom = activeRoomOverlay.onClose;
                                if (closeRoom != null) await closeRoom();
                              },
                              child: const SizedBox(
                                width: 24,
                                height: 24,
                                child: Icon(
                                  Icons.close_rounded,
                                  size: 15,
                                  color: AmirColors.goldLight,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      );
    },
  );
}
