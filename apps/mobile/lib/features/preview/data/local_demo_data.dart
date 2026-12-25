import 'package:flutter/material.dart';

class DemoUser {
  const DemoUser({
    required this.id,
    required this.nameEn,
    required this.nameAr,
    required this.handle,
    required this.initial,
    required this.color,
  });

  final String id;
  final String nameEn;
  final String nameAr;
  final String handle;
  final String initial;
  final Color color;

  String name(bool isArabic) => isArabic ? nameAr : nameEn;
}

class DemoRoom {
  const DemoRoom({
    required this.id,
    required this.titleEn,
    required this.titleAr,
    required this.category,
    required this.hostId,
    required this.listeners,
    required this.descriptionEn,
    required this.descriptionAr,
    required this.colors,
    this.coverBase64,
    this.ownerHandle,
    this.adminHandles = const [],
    this.memberHandles = const [],
    this.stars = 0,
    this.level = 0,
    this.capacity = 250,
    this.seatCount = 15,
  });

  final String id;
  final String titleEn;
  final String titleAr;
  final String category;
  final String hostId;
  final int listeners;
  final String descriptionEn;
  final String descriptionAr;
  final List<Color> colors;
  final String? coverBase64;
  final String? ownerHandle;
  final List<String> adminHandles;
  final List<String> memberHandles;
  final int stars;
  final int level;
  final int capacity;
  final int seatCount;

  String title(bool isArabic) => isArabic ? titleAr : titleEn;
  String description(bool isArabic) => isArabic ? descriptionAr : descriptionEn;
}

class DemoMoment {
  const DemoMoment({
    required this.authorId,
    required this.captionEn,
    required this.captionAr,
    required this.timeEn,
    required this.timeAr,
    required this.icon,
  });

  final String authorId;
  final String captionEn;
  final String captionAr;
  final String timeEn;
  final String timeAr;
  final IconData icon;

  String caption(bool isArabic) => isArabic ? captionAr : captionEn;
  String time(bool isArabic) => isArabic ? timeAr : timeEn;
}

class DemoGift {
  const DemoGift({
    required this.id,
    required this.nameEn,
    required this.nameAr,
    required this.price,
    required this.icon,
    required this.color,
    required this.category,
  });

  final String id;
  final String nameEn;
  final String nameAr;
  final int price;
  final IconData icon;
  final Color color;
  final String category;

  String name(bool isArabic) => isArabic ? nameAr : nameEn;
}

abstract final class LocalDemoData {
  static final users = <DemoUser>[];

  static final rooms = <DemoRoom>[];

  static final moments = <DemoMoment>[];

  static const gifts = [
    DemoGift(
      id: 'rose',
      nameEn: 'Rose',
      nameAr: 'وردة',
      price: 12,
      icon: Icons.local_florist_rounded,
      color: Color(0xFFE88B9A),
      category: 'warm',
    ),
    DemoGift(
      id: 'coffee',
      nameEn: 'Coffee',
      nameAr: 'قهوة',
      price: 24,
      icon: Icons.coffee_rounded,
      color: Color(0xFFD8A66A),
      category: 'warm',
    ),
    DemoGift(
      id: 'moon',
      nameEn: 'Moonlight',
      nameAr: 'ضوء القمر',
      price: 68,
      icon: Icons.nightlight_round,
      color: Color(0xFF9A8BE1),
      category: 'special',
    ),
    DemoGift(
      id: 'crown',
      nameEn: 'Golden crown',
      nameAr: 'تاج ذهبي',
      price: 120,
      icon: Icons.workspace_premium_rounded,
      color: Color(0xFFF59E0B),
      category: 'special',
    ),
    DemoGift(
      id: 'spark',
      nameEn: 'Spark',
      nameAr: 'بريق',
      price: 36,
      icon: Icons.auto_awesome_rounded,
      color: Color(0xFF82D0C2),
      category: 'warm',
    ),
    DemoGift(
      id: 'planet',
      nameEn: 'Little planet',
      nameAr: 'كوكب صغير',
      price: 88,
      icon: Icons.public_rounded,
      color: Color(0xFF85A6E5),
      category: 'special',
    ),
  ];

  static DemoUser user(String id) => users.isEmpty
      ? DemoUser(
          id: id,
          nameEn: 'Account',
          nameAr: 'حساب',
          handle: '@account',
          initial: 'A',
          color: const Color(0xFF9A6D83),
        )
      : users.firstWhere(
          (user) => user.id == id,
          orElse: () => users.first,
        );

  static DemoRoom room(String id) =>
      rooms.isEmpty
          ? DemoRoom(
              id: id,
              titleEn: 'Community room',
              titleAr: 'غرفة المجتمع',
              category: 'talk',
              hostId: 'account',
              listeners: 0,
              descriptionEn: 'Create a room to begin.',
              descriptionAr: 'أنشئ غرفة لتبدأ.',
              colors: const [Color(0xFF604B76), Color(0xFF24202F)],
              ownerHandle: '@account',
              seatCount: 15,
              capacity: 250,
            )
          : rooms.firstWhere(
              (room) => room.id == id,
              orElse: () => rooms.first,
            );

  static void addRoom(DemoRoom room) {
    rooms.insert(0, room);
  }
}
