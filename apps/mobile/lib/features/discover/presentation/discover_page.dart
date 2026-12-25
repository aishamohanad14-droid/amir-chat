import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../features/preview/data/local_demo_data.dart';
import '../../../shared/widgets/amir_components.dart';

class DiscoverPage extends StatefulWidget {
  const DiscoverPage({super.key});

  @override
  State<DiscoverPage> createState() => _DiscoverPageState();
}

class _DiscoverPageState extends State<DiscoverPage> {
  String _query = '';
  String _category = 'all';
  final Set<String> _following = {};

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final filteredRooms = LocalDemoData.rooms.where((room) {
      final matchesCategory = _category == 'all' || room.category == _category;
      final query = _query.trim().toLowerCase();
      final matchesQuery =
          query.isEmpty ||
          room.title(strings.isArabic).toLowerCase().contains(query) ||
          LocalDemoData.user(
            room.hostId,
          ).name(strings.isArabic).toLowerCase().contains(query);
      return matchesCategory && matchesQuery;
    }).toList();
    final filteredUsers = LocalDemoData.users.where((user) {
      final query = _query.trim().toLowerCase();
      return query.isEmpty ||
          user.name(strings.isArabic).toLowerCase().contains(query) ||
          user.handle.toLowerCase().contains(query);
    }).toList();

    return CustomScrollView(
      key: const PageStorageKey('discover-scroll'),
      slivers: [
        SliverToBoxAdapter(
          child: PageHeading(
            title: strings.discover,
            subtitle: strings.featuredCommunities,
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: AmirSpace.lg),
            child: SearchField(
              hint: strings.search,
              onChanged: (value) => setState(() => _query = value),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: AmirSpace.lg),
            child: CategoryChips(
              selected: _category,
              onSelected: (value) => setState(() => _category = value),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: AmirSpace.section),
            child: SectionHeading(
              strings.trending,
              action: strings.seeAll,
              onAction: () => context.go('/rooms'),
            ),
          ),
        ),
        if (filteredRooms.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AmirSpace.lg),
              child: PreviewStatePanel(
                kind: PreviewStateKind.empty,
                message: strings.noResults,
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: AmirSpace.lg),
            sliver: SliverList.separated(
              itemCount: filteredRooms.take(3).length,
              separatorBuilder: (_, _) => const SizedBox(height: AmirSpace.md),
              itemBuilder: (context, index) {
                final room = filteredRooms[index];
                return RoomCard(
                  room: room,
                  onTap: () => context.push('/room/${room.id}'),
                );
              },
            ),
          ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: AmirSpace.section),
            child: SectionHeading(strings.recommendedPeople),
          ),
        ),
        if (filteredUsers.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AmirSpace.lg),
              child: PreviewStatePanel(
                kind: PreviewStateKind.empty,
                message: strings.noResults,
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              AmirSpace.lg,
              0,
              AmirSpace.lg,
              AmirSpace.xl,
            ),
            sliver: SliverList.separated(
              itemCount: filteredUsers.length,
              separatorBuilder: (_, _) => const SizedBox(height: AmirSpace.sm),
              itemBuilder: (context, index) {
                final user = filteredUsers[index];
                final isFollowing = _following.contains(user.id);
                return SurfacePanel(
                  padding: const EdgeInsets.all(AmirSpace.md),
                  child: Row(
                    children: [
                      DemoAvatar(user: user, size: 44, showStatus: true),
                      const SizedBox(width: AmirSpace.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user.name(strings.isArabic),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              user.handle,
                              style: const TextStyle(
                                color: AmirColors.muted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      OutlinedButton(
                        onPressed: () => setState(() {
                          isFollowing
                              ? _following.remove(user.id)
                              : _following.add(user.id);
                        }),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: isFollowing
                              ? AmirColors.gold
                              : AmirColors.text,
                          side: BorderSide(
                            color: isFollowing
                                ? AmirColors.gold
                                : AmirColors.line,
                          ),
                        ),
                        child: Text(
                          isFollowing ? strings.followingState : strings.follow,
                        ),
                      ),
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
