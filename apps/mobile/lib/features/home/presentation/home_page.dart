import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../features/preview/data/local_demo_data.dart';
import '../../../shared/widgets/amir_components.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final isArabic = strings.isArabic;
    return CustomScrollView(
      key: const PageStorageKey('home-scroll'),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            AmirSpace.lg,
            AmirSpace.lg,
            AmirSpace.lg,
            0,
          ),
          sliver: SliverToBoxAdapter(
            child: Row(
              children: [
                const BrandMark(),
                const Spacer(),
                IconButton(
                  tooltip: strings.notifications,
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: Text(strings.notifications),
                      content: Text(strings.noNotifications),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: Text(strings.back),
                        ),
                      ],
                    ),
                  ),
                  icon: const Icon(Icons.notifications_none_rounded),
                ),
                const SizedBox(width: AmirSpace.xs),
                DemoAvatar(
                  user: LocalDemoData.user('account'),
                  size: 38,
                  showStatus: true,
                  onTap: () => context.go('/profile'),
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            AmirSpace.lg,
            AmirSpace.xl,
            AmirSpace.lg,
            0,
          ),
          sliver: SliverToBoxAdapter(
            child: Container(
              padding: const EdgeInsets.all(AmirSpace.lg),
              decoration: BoxDecoration(
                gradient: AmirColors.vipCardGradient,
                borderRadius: BorderRadius.circular(AmirRadius.lg),
                border: Border.all(
                  color: AmirColors.gold.withValues(alpha: .17),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          strings.welcome,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: AmirSpace.sm),
                        Text(
                          'Live community',
                          style: const TextStyle(
                            color: AmirColors.gold,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AmirSpace.md),
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: AmirColors.gold.withValues(alpha: .11),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.graphic_eq_rounded,
                      color: AmirColors.gold,
                      size: 27,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: AmirSpace.section),
            child: SectionHeading(
              strings.onlineNow,
              action: strings.seeAll,
              onAction: () => context.go('/discover'),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: SizedBox(
            height: 93,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: AmirSpace.lg),
              scrollDirection: Axis.horizontal,
              itemCount: LocalDemoData.users.length,
              separatorBuilder: (_, _) => const SizedBox(width: AmirSpace.md),
              itemBuilder: (context, index) => UserMiniCard(
                user: LocalDemoData.users[index],
                onTap: () => context.go('/profile'),
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: AmirSpace.section),
            child: SectionHeading(
              strings.featuredRooms,
              action: strings.seeAll,
              onAction: () => context.go('/rooms'),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: SizedBox(
            height: 190,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: AmirSpace.lg),
              scrollDirection: Axis.horizontal,
              itemCount: LocalDemoData.rooms.length,
              separatorBuilder: (_, _) => const SizedBox(width: AmirSpace.md),
              itemBuilder: (context, index) => RoomCard(
                room: LocalDemoData.rooms[index],
                featured: true,
                onTap: () =>
                    context.push('/room/${LocalDemoData.rooms[index].id}'),
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: AmirSpace.section),
            child: SectionHeading(strings.popularCategories),
          ),
        ),
        SliverToBoxAdapter(
          child: CategoryChips(
            selected: 'all',
            onSelected: (category) => context.go('/rooms?category=$category'),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: AmirSpace.section),
            child: SectionHeading(
              strings.socialActivity,
              action: strings.seeAll,
              onAction: () => context.go('/moments'),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            AmirSpace.lg,
            0,
            AmirSpace.lg,
            AmirSpace.xl,
          ),
          sliver: SliverList.separated(
            itemCount: LocalDemoData.moments.take(2).length,
            separatorBuilder: (_, _) => const SizedBox(height: AmirSpace.md),
            itemBuilder: (context, index) {
              final moment = LocalDemoData.moments[index];
              final author = LocalDemoData.user(moment.authorId);
              return SurfacePanel(
                padding: const EdgeInsets.all(AmirSpace.md),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DemoAvatar(user: author, size: 38),
                    const SizedBox(width: AmirSpace.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            author.name(isArabic),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: AmirSpace.xs),
                          Text(
                            moment.caption(isArabic),
                            style: const TextStyle(
                              color: AmirColors.muted,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(moment.icon, color: AmirColors.gold, size: 20),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
