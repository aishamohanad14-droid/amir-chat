import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../features/preview/data/local_demo_data.dart';
import '../../../shared/widgets/amir_components.dart';

class MomentsPage extends StatefulWidget {
  const MomentsPage({super.key});

  @override
  State<MomentsPage> createState() => _MomentsPageState();
}

class _MomentsPageState extends State<MomentsPage> {
  final Set<int> _liked = {};

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return CustomScrollView(
      key: const PageStorageKey('moments-scroll'),
      slivers: [
        SliverToBoxAdapter(
          child: PageHeading(
            title: strings.momentsTitle,
            subtitle: strings.momentsSubtitle,
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: AmirSpace.xl),
            child: SizedBox(
              height: 100,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: AmirSpace.lg),
                scrollDirection: Axis.horizontal,
                itemCount: LocalDemoData.users.length,
                separatorBuilder: (_, _) => const SizedBox(width: AmirSpace.md),
                itemBuilder: (context, index) {
                  final user = LocalDemoData.users[index];
                  return SizedBox(
                    width: 72,
                    child: InkWell(
                      onTap: () => showDialog<void>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: Text(user.name(strings.isArabic)),
                          content: Text(strings.sampleContent),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: Text(strings.back),
                            ),
                          ],
                        ),
                      ),
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AmirColors.gold,
                                width: 1.5,
                              ),
                            ),
                            child: DemoAvatar(user: user, size: 48),
                          ),
                          const SizedBox(height: AmirSpace.xs),
                          Text(
                            user.name(strings.isArabic),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AmirSpace.lg,
              AmirSpace.lg,
              AmirSpace.lg,
              AmirSpace.md,
            ),
            child: SurfacePanel(
              padding: const EdgeInsets.all(AmirSpace.md),
              child: Row(
                children: [
                  DemoAvatar(user: LocalDemoData.user('account'), size: 40),
                  const SizedBox(width: AmirSpace.md),
                  Expanded(
                    child: Text(
                      strings.newMoment,
                      style: const TextStyle(color: AmirColors.muted),
                    ),
                  ),
                  IconButton(
                    tooltip: strings.unavailable,
                    onPressed: () => showPreviewMessage(context),
                    icon: const Icon(
                      Icons.add_circle_outline_rounded,
                      color: AmirColors.gold,
                    ),
                  ),
                ],
              ),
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
            itemCount: LocalDemoData.moments.length,
            separatorBuilder: (_, _) => const SizedBox(height: AmirSpace.md),
            itemBuilder: (context, index) {
              final moment = LocalDemoData.moments[index];
              final author = LocalDemoData.user(moment.authorId);
              final liked = _liked.contains(index);
              return SurfacePanel(
                padding: EdgeInsets.zero,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(AmirSpace.lg),
                      child: Row(
                        children: [
                          DemoAvatar(
                            user: author,
                            size: 42,
                            onTap: () => context.go('/profile'),
                          ),
                          const SizedBox(width: AmirSpace.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  author.name(strings.isArabic),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  moment.time(strings.isArabic),
                                  style: const TextStyle(
                                    color: AmirColors.muted,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: strings.unavailable,
                            onPressed: () => showPreviewMessage(context),
                            icon: const Icon(
                              Icons.more_horiz_rounded,
                              color: AmirColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      height: 154,
                      margin: const EdgeInsets.symmetric(
                        horizontal: AmirSpace.lg,
                      ),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            author.color.withValues(alpha: .65),
                            AmirColors.elevated,
                          ],
                        ),
                        borderRadius: BorderRadius.circular(AmirRadius.sm),
                      ),
                      child: Center(
                        child: Icon(
                          moment.icon,
                          size: 48,
                          color: Colors.white.withValues(alpha: .85),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AmirSpace.lg,
                        AmirSpace.md,
                        AmirSpace.lg,
                        AmirSpace.xs,
                      ),
                      child: Text(
                        moment.caption(strings.isArabic),
                        style: const TextStyle(height: 1.45),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AmirSpace.sm,
                        0,
                        AmirSpace.sm,
                        AmirSpace.sm,
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: strings.selected,
                            onPressed: () => setState(
                              () => liked
                                  ? _liked.remove(index)
                                  : _liked.add(index),
                            ),
                            icon: Icon(
                              liked
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              color: liked ? AmirColors.red : AmirColors.muted,
                            ),
                          ),
                          Text(
                            '${liked ? 13 : 12}',
                            style: const TextStyle(
                              color: AmirColors.muted,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(width: AmirSpace.md),
                          IconButton(
                            tooltip: strings.unavailable,
                            onPressed: () => showPreviewMessage(context),
                            icon: const Icon(
                              Icons.mode_comment_outlined,
                              color: AmirColors.muted,
                            ),
                          ),
                          const Spacer(),
                        ],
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
