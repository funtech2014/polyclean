import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_text_styles.dart';
import '../core/theme/app_spacing.dart';
import 'buttons.dart';

/// App Card: roomy radius, hairline border, layered ambient shadow, and a
/// signature status rail bonded to its left edge when a status is provided.
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;
  final String? status;

  const AppCard({
    super.key,
    required this.child,
    this.padding,
    this.onTap,
    this.status,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppSpacing.cardRadiusLg);
    final hasStatus = status != null && status!.isNotEmpty;

    Widget cardContent = Padding(
      padding: padding ?? const EdgeInsets.all(AppSpacing.md16),
      child: child,
    );

    // The rail runs flush to the card's edge and is clipped to its corner
    // radius, so it reads as part of the surface rather than a floating bar.
    if (hasStatus) {
      final railColor = AppColors.getStatusColor(status!);
      cardContent = IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 4, color: railColor),
            Expanded(
              child: Padding(
                padding: padding ?? const EdgeInsets.all(AppSpacing.md16),
                child: child,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: radius,
        border: Border.all(color: AppColors.border, width: 1.0),
        boxShadow: AppSpacing.shadowSoft,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          splashColor: AppColors.primary.withOpacity(0.06),
          highlightColor: AppColors.primary.withOpacity(0.03),
          child: cardContent,
        ),
      ),
    );
  }
}

/// Status pill: a tinted capsule with a leading dot, so status is legible at a
/// glance from colour alone and still readable without it.
class StatusChip extends StatelessWidget {
  final String status;

  const StatusChip({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final label = status.replaceAll('_', ' ').toUpperCase();
    final color = AppColors.getStatusColor(status);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.getStatusSurfaceColor(status),
        borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: AppTextStyles.eyebrow.copyWith(
              color: color,
              fontWeight: FontWeight.w800,
              height: 1.0,
            ),
          ),
        ],
      ),
    );
  }
}

/// Priority tag rendered as a small tinted capsule, so it reads as deliberate
/// metadata instead of competing with a card title's weight.
class PriorityChip extends StatelessWidget {
  final String priority;

  const PriorityChip({super.key, required this.priority});

  @override
  Widget build(BuildContext context) {
    final p = priority.toLowerCase();
    final color = p == 'high'
        ? AppColors.danger
        : (p == 'medium' ? AppColors.warning : AppColors.muted);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
      ),
      child: Text(
        priority.toUpperCase(),
        style: AppTextStyles.eyebrow.copyWith(
          color: color,
          fontWeight: FontWeight.w800,
          fontSize: AppColors.sizeEyebrowSmall,
          height: 1.0,
        ),
      ),
    );
  }
}

/// Section Header
class SectionHeader extends StatelessWidget {
  final String? eyebrow;
  final String title;
  final String? actionText;
  final VoidCallback? onActionTap;

  const SectionHeader({
    super.key,
    this.eyebrow,
    required this.title,
    this.actionText,
    this.onActionTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (eyebrow != null) ...[
          Text(eyebrow!.toUpperCase(), style: AppTextStyles.eyebrow),
          const SizedBox(height: AppSpacing.xs4),
        ],
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                title,
                style: AppTextStyles.subhead.copyWith(
                  fontWeight: FontWeight.w700,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            // Action reads as a tappable pill rather than loose text, which
            // gives it a real hit target and a clearer affordance.
            if (actionText != null && onActionTap != null)
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: onActionTap,
                  borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          actionText!,
                          style: AppTextStyles.bodyMediumPrimary.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 2),
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: 16,
                          color: AppColors.primary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Empty State
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String headline;
  final String description;
  final String? actionText;
  final VoidCallback? onActionTap;
  final bool compact;

  const EmptyState({
    super.key,
    required this.icon,
    required this.headline,
    required this.description,
    this.actionText,
    this.onActionTap,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final vertPadding = compact ? 16.0 : AppSpacing.xxxl40;
    final iconSize = compact ? 24.0 : 40.0;
    final iconPadding = compact ? 10.0 : AppSpacing.md16;

    return Container(
      width: double.infinity,
      margin: compact
          ? EdgeInsets.zero
          : const EdgeInsets.symmetric(
              horizontal: AppSpacing.screenHorizontalPadding,
            ),
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: vertPadding),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadiusLg),
        border: Border.all(color: AppColors.border),
        boxShadow: AppSpacing.shadowSoft,
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Concentric halo around the glyph — softens the "nothing here"
            // moment instead of presenting a hard empty box.
            Container(
              padding: EdgeInsets.all(compact ? 5 : 8),
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.05),
                shape: BoxShape.circle,
              ),
              child: Container(
                padding: EdgeInsets.all(iconPadding),
                decoration: const BoxDecoration(
                  color: AppColors.primarySurface,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: iconSize, color: AppColors.primary),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              headline,
              style: compact
                  ? AppTextStyles.bodyLarge.copyWith(
                      fontWeight: FontWeight.bold,
                      color: AppColors.ink,
                    )
                  : AppTextStyles.h3,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              description,
              style: compact
                  ? AppTextStyles.bodyMediumMuted.copyWith(fontSize: 12)
                  : AppTextStyles.bodyMediumMuted,
              textAlign: TextAlign.center,
            ),
            if (actionText != null && onActionTap != null) ...[
              const SizedBox(height: 16),
              SizedBox(
                width: compact ? 140 : 180,
                height: compact ? 38 : null,
                child: PrimaryButton(text: actionText!, onPressed: onActionTap),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Shimmer Loading Skeleton
class LoadingSkeleton extends StatelessWidget {
  final int count;
  final double height;

  const LoadingSkeleton({super.key, this.count = 3, this.height = 100});

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: count,
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s8),
      itemBuilder: (context, index) {
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.cardVerticalGap),
          child: Shimmer.fromColors(
            baseColor: AppColors.surfaceAlt,
            highlightColor: AppColors.border.withOpacity(0.4),
            child: Container(
              height: height,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Compact metric/stat tile used by dashboards and profile summaries.
/// Centralizes the metric-card pattern that used to be a private helper
/// duplicated in the admin dashboard and user profile screens.
class StatTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color? accentColor;
  final bool compact;

  const StatTile({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.accentColor,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = accentColor ?? AppColors.primary;
    return Container(
      clipBehavior: Clip.antiAlias,
      padding: EdgeInsets.all(compact ? 12 : 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadiusLg),
        border: Border.all(color: AppColors.border),
        boxShadow: AppSpacing.shadowSoft,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: EdgeInsets.all(compact ? 7 : 9),
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(AppSpacing.iconBadgeRadius),
            ),
            child: Icon(icon, size: compact ? 15 : 19, color: color),
          ),
          SizedBox(height: compact ? 10 : 14),
          Text(
            value,
            style: (compact ? AppTextStyles.h3 : AppTextStyles.statNumber)
                .copyWith(color: AppColors.ink, fontWeight: FontWeight.w800),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: compact
                ? AppTextStyles.eyebrow.copyWith(
                    fontWeight: FontWeight.w600,
                    height: 1.2,
                  )
                : AppTextStyles.bodyMediumMuted,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

/// Plain list row used across settings-style screens (icon, title, subtitle,
/// trailing chevron by default). Pairs with [SettingsSwitchTile] below.
class SettingsTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Color? iconColor;
  final bool isDestructive;
  final Widget? trailing;

  const SettingsTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
    this.iconColor,
    this.isDestructive = false,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final color = isDestructive
        ? AppColors.danger
        : (iconColor ?? AppColors.primary);
    return ListTile(
      onTap: onTap,
      contentPadding: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.tileRadius),
      ),
      leading: Container(
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          color: color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(AppSpacing.iconBadgeRadius),
        ),
        child: Icon(icon, size: 20, color: color),
      ),
      title: Text(
        title,
        style: AppTextStyles.bodyLarge.copyWith(
          color: isDestructive ? AppColors.danger : AppColors.ink,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: subtitle != null
          ? Text(subtitle!, style: AppTextStyles.bodyMediumMuted)
          : null,
      trailing:
          trailing ??
          Icon(
            Icons.chevron_right_rounded,
            color: AppColors.muted.withOpacity(0.7),
          ),
    );
  }
}

/// Same visual language as [SettingsTile] but with a trailing switch instead
/// of a chevron/onTap.
class SettingsSwitchTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final Color? iconColor;

  const SettingsSwitchTile({
    super.key,
    required this.icon,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return SettingsTile(
      icon: icon,
      title: title,
      subtitle: subtitle,
      iconColor: iconColor,
      trailing: Switch.adaptive(value: value, onChanged: onChanged),
    );
  }
}

/// Compact 2-column grid tile for bin listings ("Bins Near You", "Find
/// Bins"). Kept decoupled from BinModel like the rest of this library —
/// callers pass primitive fields.
class BinGridTile extends StatelessWidget {
  final String name;
  final String zone;
  final String fillLevel;
  final String? distanceLabel;
  final int? activityCount;
  final VoidCallback? onTap;

  const BinGridTile({
    super.key,
    required this.name,
    required this.zone,
    required this.fillLevel,
    this.distanceLabel,
    this.activityCount,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isFull = fillLevel.toLowerCase() == 'full';
    final accent = AppColors.getFillLevelColor(fillLevel);
    final radius = BorderRadius.circular(AppSpacing.cardRadiusLg);

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: radius,
        border: Border.all(color: AppColors.border),
        boxShadow: AppSpacing.shadowSoft,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          splashColor: accent.withOpacity(0.08),
          highlightColor: accent.withOpacity(0.04),
          child: Stack(
            children: [
              // Soft corner wash tinted by fill state — carries the status
              // colour across the whole card instead of only the pill.
              Positioned(
                top: -30,
                right: -30,
                child: Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accent.withOpacity(0.10),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(13),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: accent.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(
                              AppSpacing.iconBadgeRadius,
                            ),
                          ),
                          child: Icon(
                            Icons.delete_rounded,
                            color: accent,
                            size: 18,
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.getFillLevelSurfaceColor(
                              fillLevel,
                            ),
                            borderRadius: BorderRadius.circular(
                              AppSpacing.chipRadius,
                            ),
                          ),
                          child: Text(
                            isFull ? 'FULL' : 'EMPTY',
                            style: AppTextStyles.eyebrow.copyWith(
                              color: accent,
                              fontSize: AppColors.sizeEyebrowSmall,
                              fontWeight: FontWeight.w800,
                              height: 1.0,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 11),
                    Text(
                      name,
                      style: AppTextStyles.bodyLarge.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                        height: 1.25,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        const Icon(
                          Icons.place_outlined,
                          size: 12,
                          color: AppColors.muted,
                        ),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            zone,
                            style: AppTextStyles.bodyMediumMuted.copyWith(
                              height: 1.2,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    // Absorbs slack so the meta row always sits on the card's
                    // baseline, keeping a tidy grid across varied content.
                    const Spacer(),
                    if (distanceLabel != null || activityCount != null)
                      Row(
                        children: [
                          if (distanceLabel != null)
                            Flexible(
                              child: _MetaPill(
                                icon: Icons.near_me_rounded,
                                label: distanceLabel!,
                              ),
                            ),
                          if (distanceLabel != null && activityCount != null)
                            const SizedBox(width: 5),
                          if (activityCount != null)
                            _MetaPill(
                              icon: Icons.chat_bubble_rounded,
                              label: '$activityCount',
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Small tinted capsule for a card's secondary metadata (distance, counts).
class _MetaPill extends StatelessWidget {
  final IconData icon;
  final String label;

  const _MetaPill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: AppColors.muted),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              style: AppTextStyles.bodyMediumMuted.copyWith(
                fontSize: AppColors.sizeEyebrow,
                fontWeight: FontWeight.w600,
                height: 1.0,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// Label/value row used by detail and telemetry-style screens. Unifies the
/// previously duplicated `_buildTimelineRow` (report detail) and
/// `_buildTelemetryRow` (admin debug) private helpers. Without an [icon] it
/// renders as a compact label-left/value-right telemetry row; with an [icon]
/// it renders as a timeline entry (status icon + stacked label/value).
class DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final IconData? icon;
  final Color? valueColor;
  final bool isDone;
  final bool highlight;

  const DetailRow({
    super.key,
    required this.label,
    required this.value,
    this.icon,
    this.valueColor,
    this.isDone = false,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    if (icon == null) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label.toUpperCase(), style: AppTextStyles.eyebrow),
          const SizedBox(width: AppSpacing.md),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: AppTextStyles.bodyLarge.copyWith(
                fontWeight: FontWeight.w700,
                color: valueColor ?? AppColors.ink,
              ),
            ),
          ),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          color: highlight
              ? AppColors.success
              : (isDone ? AppColors.primary : AppColors.muted),
          size: 20,
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label.toUpperCase(),
                style: AppTextStyles.eyebrow.copyWith(
                  fontSize: AppColors.sizeEyebrowSmall,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: AppTextStyles.bodyLarge.copyWith(
                  color:
                      valueColor ?? (isDone ? AppColors.ink : AppColors.muted),
                  fontWeight: isDone ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
