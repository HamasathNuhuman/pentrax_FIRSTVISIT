import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../core/browser_notifications.dart';
import '../core/theme.dart';
import '../providers/app_state_provider.dart';
import '../providers/auth_provider.dart';
import '../widgets/common_widgets.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool _onlyUnread = false;
  String _browserPermission = BrowserUtils.getNotificationPermission();

  IconData _iconForCategory(String category) {
    switch (category) {
      case 'appointment_confirmation':
        return Icons.event_available_rounded;
      case 'reminder_24h':
      case 'reminder_1h':
      case 'reminder_15m':
        return Icons.alarm_rounded;
      case 'missing_documents':
        return Icons.warning_amber_rounded;
      case 'queue_approaching':
        return Icons.directions_walk_rounded;
      case 'your_turn':
        return Icons.campaign_rounded;
      case 'appointment_cancelled':
        return Icons.event_busy_rounded;
      case 'appointment_rescheduled':
        return Icons.update_rounded;
      default:
        return Icons.notifications_rounded;
    }
  }

  Color _colorForCategory(String category) {
    switch (category) {
      case 'your_turn':
      case 'appointment_confirmation':
        return CivicTheme.statusSuccess;
      case 'missing_documents':
      case 'queue_approaching':
      case 'reminder_15m':
        return CivicTheme.statusWarning;
      case 'appointment_cancelled':
        return CivicTheme.statusDanger;
      default:
        return CivicTheme.primaryBlue;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppStateProvider>();
    final auth = context.watch<AuthProvider>();
    final all = state.notifications;
    final items = _onlyUnread ? all.where((n) => !n.isRead).toList() : all;

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        SectionHeader(
          title: 'Smart Notifications Centre',
          subtitle:
              'Automatic appointment confirmations, 24h / 1h / 15m reminders, missing document alerts, and live queue turn notifications.',
          trailing: Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  await state.triggerNotificationSweep();
                  messenger.showSnackBar(
                    const SnackBar(
                        content: Text('Checked scheduled reminders & missing documents.')),
                  );
                },
                icon: const Icon(Icons.sync_rounded, size: 18),
                label: const Text('Check Due Reminders'),
              ),
              FilledButton.icon(
                onPressed: state.unreadNotificationsCount > 0
                    ? () => state.markAllNotificationsRead()
                    : null,
                icon: const Icon(Icons.done_all_rounded, size: 18),
                label: const Text('Mark All Read'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Browser Push Notification Bar
        Card(
          color: CivicTheme.softBlueBg,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 16,
              runSpacing: 10,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.notifications_active_outlined,
                        color: CivicTheme.primaryBlue),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Browser Push Notifications',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          'Browser permission: $_browserPermission • Account preference: ${(auth.user?.browserNotificationsEnabled ?? true) ? "Enabled" : "Paused"}',
                          style: const TextStyle(
                              fontSize: 12.5, color: CivicTheme.textSecondary),
                        ),
                      ],
                    ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    if (_browserPermission != 'granted')
                      OutlinedButton.icon(
                        onPressed: () async {
                          final perm =
                              await BrowserUtils.requestNotificationPermission();
                          setState(() => _browserPermission = perm);
                          if (perm == 'granted') {
                            BrowserUtils.showBrowserNotification(
                              'CivicEase Notifications Enabled',
                              'You will now receive live reminder & queue turn alerts in your browser.',
                            );
                          }
                        },
                        icon: const Icon(Icons.notifications_on_outlined, size: 17),
                        label: const Text('Enable Browser Push'),
                      ),
                    FilterChip(
                      label: const Text('Unread Only'),
                      selected: _onlyUnread,
                      onSelected: (v) => setState(() => _onlyUnread = v),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),

        if (items.isEmpty)
          const EmptyStateCard(
            icon: Icons.notifications_none_rounded,
            title: 'You Are All Caught Up',
            description:
                'Automatic confirmations, appointment reminders, missing document alerts, and queue updates will appear here.',
          )
        else
          for (final n in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                color: n.isRead ? CivicTheme.cardWhite : const Color(0xFFF3F9FE),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: _colorForCategory(n.category)
                              .withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          _iconForCategory(n.category),
                          color: _colorForCategory(n.category),
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  n.title,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: n.isRead
                                        ? FontWeight.w600
                                        : FontWeight.w800,
                                  ),
                                ),
                                StatusBadge(
                                  label: n.category.replaceAll('_', ' '),
                                ),
                                if (n.deliveredAt == null)
                                  const StatusBadge(
                                    label: 'Scheduled',
                                    color: CivicTheme.accentTeal,
                                    bgColor: CivicTheme.softTealBg,
                                  ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              n.message,
                              style: const TextStyle(
                                fontSize: 13.5,
                                color: CivicTheme.textPrimary,
                                height: 1.45,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Scheduled: ${DateFormat('yyyy-MM-dd HH:mm').format(n.scheduledFor.toLocal())}',
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: CivicTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!n.isRead)
                        TextButton(
                          onPressed: () => state.markNotificationRead(n.id),
                          child: const Text('Mark Read'),
                        ),
                    ],
                  ),
                ),
              ),
            ),
      ],
    );
  }
}
