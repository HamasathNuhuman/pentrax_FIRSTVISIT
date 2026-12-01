import 'package:flutter/material.dart';
import '../core/theme.dart';

IconData mapServiceIcon(String iconName) {
  switch (iconName) {
    case 'badge':
      return Icons.badge_rounded;
    case 'child_care':
      return Icons.article_rounded;
    case 'flight_takeoff':
      return Icons.flight_takeoff_rounded;
    case 'directions_car':
      return Icons.directions_car_rounded;
    case 'verified':
      return Icons.verified_rounded;
    default:
      return Icons.description_rounded;
  }
}

class StatusBadge extends StatelessWidget {
  final String label;
  final Color? color;
  final Color? bgColor;

  const StatusBadge({
    super.key,
    required this.label,
    this.color,
    this.bgColor,
  });

  factory StatusBadge.fromStatus(String status) {
    final s = status.toLowerCase();
    if (s == 'passed' ||
        s == 'completed' ||
        s == 'ready' ||
        s == 'serving' ||
        s == 'booked' ||
        s == 'verified' ||
        s == 'eligible') {
      return StatusBadge(
        label: status,
        color: CivicTheme.statusSuccess,
        bgColor: CivicTheme.statusSuccessBg,
      );
    }
    if (s == 'needs review' ||
        s == 'needs_review' ||
        s == 'approaching' ||
        s == 'in_progress' ||
        s == 'rescheduled' ||
        s == 'checked_in' ||
        s == 'waiting' ||
        s == 'pending') {
      return StatusBadge(
        label: status.replaceAll('_', ' '),
        color: CivicTheme.statusWarning,
        bgColor: CivicTheme.statusWarningBg,
      );
    }
    return StatusBadge(
      label: status.replaceAll('_', ' '),
      color: CivicTheme.statusDanger,
      bgColor: CivicTheme.statusDangerBg,
    );
  }

  @override
  Widget build(BuildContext context) {
    final fg = color ?? CivicTheme.primaryBlue;
    final bg = bgColor ?? CivicTheme.softBlueBg;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: fg.withValues(alpha: 0.25)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: fg,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class MetricStatCard extends StatelessWidget {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color accentColor;
  final VoidCallback? onTap;

  const MetricStatCard({
    super.key,
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    this.accentColor = CivicTheme.primaryBlue,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, color: accentColor, size: 22),
                  ),
                  if (onTap != null)
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 14,
                      color: CivicTheme.textSecondary.withValues(alpha: 0.6),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: CivicTheme.textPrimary,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: CivicTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 12,
                  color: CivicTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget? trailing;

  const SectionHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 16,
      runSpacing: 12,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: CivicTheme.textPrimary,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 13.5,
                color: CivicTheme.textSecondary,
              ),
            ),
          ],
        ),
        ?trailing,
      ],
    );
  }
}

class EmptyStateCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final String? actionLabel;
  final VoidCallback? onAction;

  const EmptyStateCard({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: const BoxDecoration(
                    color: CivicTheme.softTealBg,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 34, color: CivicTheme.accentTeal),
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: CivicTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  description,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: CivicTheme.textSecondary,
                    height: 1.45,
                  ),
                ),
                if (actionLabel != null && onAction != null) ...[
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: onAction,
                    icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                    label: Text(actionLabel!),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
