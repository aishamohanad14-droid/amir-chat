import 'package:flutter/material.dart';
import 'dart:convert';

import '../../core/localization/app_strings.dart';
import '../../core/theme/design_tokens.dart';
import '../../features/preview/data/local_demo_data.dart';

class PageHeading extends StatelessWidget {
  const PageHeading({
    required this.title,
    this.subtitle,
    this.trailing,
    super.key,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AmirSpace.lg,
      AmirSpace.lg,
      AmirSpace.lg,
      0,
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: AmirSpace.xs),
                Text(
                  subtitle!,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: AmirColors.muted),
                ),
              ],
            ],
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

class SectionHeading extends StatelessWidget {
  const SectionHeading(this.title, {this.action, this.onAction, super.key});

  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(
      AmirSpace.lg,
      0,
      AmirSpace.lg,
      AmirSpace.md,
    ),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        if (action != null)
          TextButton(
            onPressed: onAction,
            child: Text(
              action!,
              style: const TextStyle(color: AmirColors.gold),
            ),
          ),
      ],
    ),
  );
}

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final mark = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: compact ? 34 : 40,
          height: compact ? 34 : 40,
          decoration: BoxDecoration(
            gradient: AmirColors.goldGradient,
            borderRadius: BorderRadius.circular(13),
            boxShadow: const [AmirElevation.glow],
          ),
          alignment: Alignment.center,
          child: const Icon(
            Icons.mic_rounded,
            color: AmirColors.background,
            size: 23,
          ),
        ),
        if (!compact) ...[
          const SizedBox(width: AmirSpace.sm),
          Text(
            AppStrings.of(context).appName,
            style: const TextStyle(
              color: AmirColors.text,
              fontSize: 15,
              letterSpacing: 1.3,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ],
    );
    return Semantics(
      label: AppStrings.of(context).appName,
      child: ExcludeSemantics(child: mark),
    );
  }
}

class DemoAvatar extends StatelessWidget {
  const DemoAvatar({
    required this.user,
    this.size = 46,
    this.showStatus = false,
    this.isSpeaking = false,
    this.onTap,
    super.key,
  });

  final DemoUser user;
  final double size;
  final bool showStatus;
  final bool isSpeaking;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final avatar = Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          padding: EdgeInsets.all(isSpeaking ? 2 : 0),
          decoration: BoxDecoration(
            shape: isSpeaking ? BoxShape.circle : BoxShape.rectangle,
            gradient: isSpeaking ? AmirColors.goldGradient : null,
            border: isSpeaking
                ? Border.all(
                    color: AmirColors.gold.withValues(alpha: .35),
                    width: 1,
                  )
                : null,
            boxShadow: isSpeaking ? const [AmirElevation.glow] : null,
          ),
          child: CircleAvatar(
            radius: isSpeaking ? (size / 2) - 2 : size / 2,
            backgroundColor: user.color,
            child: Text(
              user.initial,
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: size * .38,
              ),
            ),
          ),
        ),
        if (showStatus)
          PositionedDirectional(
            bottom: 0,
            end: 0,
            child: Container(
              width: size * .25,
              height: size * .25,
              decoration: BoxDecoration(
                color: AmirColors.green,
                shape: BoxShape.circle,
                border: Border.all(color: AmirColors.background, width: 2),
              ),
            ),
          ),
      ],
    );
    return Semantics(
      label: user.name(AppStrings.of(context).isArabic),
      button: onTap != null,
      child: GestureDetector(onTap: onTap, child: avatar),
    );
  }
}

class CategoryChips extends StatelessWidget {
  const CategoryChips({
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final categories = {
      'all': strings.all,
      'music': strings.music,
      'talk': strings.talk,
      'culture': strings.culture,
      'games': strings.games,
    };
    return SizedBox(
      height: 42,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: AmirSpace.lg),
        scrollDirection: Axis.horizontal,
        itemCount: categories.length,
        separatorBuilder: (_, _) => const SizedBox(width: AmirSpace.sm),
        itemBuilder: (context, index) {
          final entry = categories.entries.elementAt(index);
          final isSelected = selected == entry.key;
          return Semantics(
            button: true,
            selected: isSelected,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(AmirRadius.pill),
                onTap: () => onSelected(entry.key),
                child: AnimatedContainer(
                  duration: AmirMotion.short,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AmirSpace.lg,
                    vertical: AmirSpace.sm,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected ? null : AmirColors.surface,
                    gradient: isSelected ? AmirColors.goldGradient : null,
                    borderRadius: BorderRadius.circular(AmirRadius.pill),
                    border: Border.all(
                      color: isSelected ? AmirColors.gold : AmirColors.line,
                    ),
                    boxShadow: isSelected
                        ? const [AmirElevation.orangeGlow]
                        : null,
                  ),
                  child: Text(
                    entry.value,
                    style: TextStyle(
                      color: isSelected
                          ? AmirColors.background
                          : AmirColors.text,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class SearchField extends StatelessWidget {
  const SearchField({required this.hint, required this.onChanged, super.key});

  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AmirSpace.lg),
    child: TextField(
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: const Icon(Icons.search_rounded, color: AmirColors.muted),
        isDense: true,
      ),
    ),
  );
}

class PrimaryActionButton extends StatelessWidget {
  const PrimaryActionButton({
    required this.label,
    required this.onPressed,
    this.icon,
    super.key,
  });

  final String label;
  final VoidCallback onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => GoldGradientButton(
    text: label,
    icon:
        icon ??
        (Directionality.of(context) == TextDirection.rtl
            ? Icons.arrow_back_rounded
            : Icons.arrow_forward_rounded),
    onPressed: onPressed,
  );
}

class GoldGradientButton extends StatelessWidget {
  const GoldGradientButton({
    required this.text,
    required this.onPressed,
    this.icon,
    super.key,
  });

  final String text;
  final IconData? icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: AmirColors.goldGradient,
      borderRadius: BorderRadius.circular(AmirRadius.sm),
      boxShadow: const [AmirElevation.orangeGlow],
    ),
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(AmirRadius.sm),
        child: SizedBox(
          width: double.infinity,
          height: AmirControlSize.buttonHeight,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: AmirIconSize.md, color: Colors.white),
                const SizedBox(width: AmirSpace.sm),
              ],
              Text(
                text,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class GlowingVoiceSeat extends StatelessWidget {
  const GlowingVoiceSeat({
    required this.letter,
    this.isSpeaking = false,
    this.size = 64,
    super.key,
  });

  final String letter;
  final bool isSpeaking;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: isSpeaking ? AmirColors.goldGradient : null,
      color: isSpeaking ? null : AmirColors.elevated,
      border: Border.all(
        color: isSpeaking ? AmirColors.goldLight : AmirColors.goldBorder,
        width: isSpeaking ? 2.5 : 1.2,
      ),
      boxShadow: isSpeaking ? const [AmirElevation.glow] : null,
    ),
    alignment: Alignment.center,
    child: Text(
      letter,
      style: const TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.bold,
        color: Colors.white,
      ),
    ),
  );
}

class SecondaryActionButton extends StatelessWidget {
  const SecondaryActionButton({
    required this.label,
    required this.onPressed,
    this.icon,
    super.key,
  });

  final String label;
  final VoidCallback onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: onPressed,
    icon: Icon(
      icon ??
          (Directionality.of(context) == TextDirection.rtl
              ? Icons.arrow_back_rounded
              : Icons.arrow_forward_rounded),
      size: AmirIconSize.md,
    ),
    label: Text(label),
    style: OutlinedButton.styleFrom(
      foregroundColor: AmirColors.gold,
      minimumSize: const Size(0, AmirControlSize.buttonHeight),
      side: const BorderSide(color: AmirColors.gold),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AmirRadius.sm),
      ),
    ),
  );
}

class PremiumBadge extends StatelessWidget {
  const PremiumBadge({super.key});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
      gradient: AmirColors.goldGradient,
      borderRadius: BorderRadius.circular(AmirRadius.pill),
      boxShadow: const [AmirElevation.glow],
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          Icons.workspace_premium_rounded,
          size: 13,
          color: AmirColors.background,
        ),
        const SizedBox(width: 4),
        Text(
          AppStrings.of(context).vip,
          style: const TextStyle(
            color: AmirColors.background,
            fontSize: 10,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    ),
  );
}

enum PreviewStateKind { loading, empty, error }

class PreviewStatePanel extends StatelessWidget {
  const PreviewStatePanel({
    required this.kind,
    required this.message,
    this.onRetry,
    super.key,
  });

  final PreviewStateKind kind;
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final icon = switch (kind) {
      PreviewStateKind.loading => null,
      PreviewStateKind.empty => Icons.inbox_outlined,
      PreviewStateKind.error => Icons.error_outline_rounded,
    };
    return SurfacePanel(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (kind == PreviewStateKind.loading)
            const CircularProgressIndicator(color: AmirColors.gold)
          else
            Icon(
              icon,
              size: AmirIconSize.hero,
              color: kind == PreviewStateKind.error
                  ? AmirColors.red
                  : AmirColors.muted,
            ),
          const SizedBox(height: AmirSpace.md),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AmirColors.muted),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: AmirSpace.md),
            TextButton(
              onPressed: onRetry,
              child: Text(AppStrings.of(context).tryAgain),
            ),
          ],
        ],
      ),
    );
  }
}

class SurfacePanel extends StatelessWidget {
  const SurfacePanel({
    required this.child,
    this.padding = const EdgeInsets.all(AmirSpace.lg),
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: padding,
    decoration: BoxDecoration(
      color: AmirColors.surface,
      borderRadius: BorderRadius.circular(AmirRadius.md),
      border: Border.all(color: AmirColors.line),
      boxShadow: const [AmirElevation.card],
    ),
    child: child,
  );
}

class GiftPreviewTile extends StatelessWidget {
  const GiftPreviewTile({
    required this.gift,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final DemoGift gift;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AmirRadius.md),
        child: AnimatedContainer(
          duration: AmirMotion.short,
          decoration: BoxDecoration(
            color: AmirColors.surface,
            borderRadius: BorderRadius.circular(AmirRadius.md),
            border: Border.all(
              color: selected ? AmirColors.gold : AmirColors.line,
              width: selected ? 1.5 : 1,
            ),
            boxShadow: selected
                ? const [AmirElevation.orangeGlow]
                : const [AmirElevation.card],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: gift.color.withValues(alpha: .13),
                  shape: BoxShape.circle,
                ),
                child: Icon(gift.icon, size: 29, color: gift.color),
              ),
              const SizedBox(height: AmirSpace.md),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AmirSpace.sm),
                child: Text(
                  gift.name(strings.isArabic),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: AmirSpace.xs),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.circle, size: 10, color: AmirColors.gold),
                  const SizedBox(width: AmirSpace.xs),
                  Text(
                    '${gift.price} ${strings.coins}',
                    style: const TextStyle(
                      color: AmirColors.muted,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class RoomCard extends StatelessWidget {
  const RoomCard({
    required this.room,
    required this.onTap,
    this.featured = false,
    super.key,
  });

  final DemoRoom room;
  final VoidCallback onTap;
  final bool featured;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final host = room.ownerHandle == null
        ? LocalDemoData.user(room.hostId)
        : DemoUser(
            id: room.hostId,
            nameEn: room.ownerHandle!,
            nameAr: room.ownerHandle!,
            handle: room.ownerHandle!,
            initial: room.ownerHandle!.isEmpty
                ? '?'
                : room.ownerHandle!.substring(0, 1).toUpperCase(),
            color: const Color(0xFF9A6D83),
          );
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(AmirRadius.md),
        onTap: onTap,
        child: Ink(
          width: featured ? 280 : null,
          padding: const EdgeInsets.all(AmirSpace.lg),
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
            borderRadius: BorderRadius.circular(AmirRadius.md),
            border: Border.all(color: AmirColors.line),
            boxShadow: const [AmirElevation.card],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      gradient: AmirColors.goldGradient,
                      borderRadius: BorderRadius.circular(AmirRadius.pill),
                      boxShadow: const [AmirElevation.orangeGlow],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(
                            color: AmirColors.background,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          strings.live,
                          style: const TextStyle(
                            color: AmirColors.text,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    Icons.graphic_eq_rounded,
                    color: AmirColors.gold.withValues(alpha: .9),
                    size: 20,
                  ),
                ],
              ),
              const SizedBox(height: AmirSpace.lg),
              Text(
                room.title(strings.isArabic),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: featured ? 18 : 16,
                  fontWeight: FontWeight.w700,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: AmirSpace.md),
              Row(
                children: [
                  DemoAvatar(user: host, size: 30, showStatus: true),
                  const SizedBox(width: AmirSpace.sm),
                  Expanded(
                    child: room.ownerHandle == null
                        ? Text(
                            host.name(strings.isArabic),
                            style: const TextStyle(
                              color: AmirColors.muted,
                              fontSize: 12,
                            ),
                          )
                        : Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(
                              host.name(strings.isArabic),
                              style: const TextStyle(
                                color: AmirColors.muted,
                                fontSize: 12,
                              ),
                            ),
                          ),
                  ),
                  const Icon(
                    Icons.people_alt_outlined,
                    size: 15,
                    color: AmirColors.muted,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${room.listeners}',
                    style: const TextStyle(
                      color: AmirColors.text,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class UserMiniCard extends StatelessWidget {
  const UserMiniCard({required this.user, this.onTap, super.key});

  final DemoUser user;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return SizedBox(
      width: 82,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AmirRadius.sm),
        child: Column(
          children: [
            DemoAvatar(user: user, size: 54, showStatus: true, onTap: onTap),
            const SizedBox(height: AmirSpace.sm),
            Text(
              user.name(strings.isArabic),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

void showPreviewMessage(BuildContext context) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(AppStrings.of(context).unavailable)));
}
