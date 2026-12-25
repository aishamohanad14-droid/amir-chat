import 'package:flutter/foundation.dart';

class ActiveRoomOverlayController extends ChangeNotifier {
  String? roomId;
  String? roomTitle;
  bool isMinimized = false;
  Future<bool> Function()? onClose;

  void minimize({
    required String id,
    required String title,
    required Future<bool> Function() closeRoom,
  }) {
    roomId = id;
    roomTitle = title;
    onClose = closeRoom;
    isMinimized = true;
    notifyListeners();
  }

  void restore() {
    if (roomId == null) return;
    isMinimized = false;
    notifyListeners();
  }

  void clear() {
    roomId = null;
    roomTitle = null;
    onClose = null;
    isMinimized = false;
    notifyListeners();
  }
}

final activeRoomOverlay = ActiveRoomOverlayController();
