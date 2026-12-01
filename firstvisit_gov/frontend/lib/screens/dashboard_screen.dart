import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/constants.dart';
import '../core/theme.dart';
import '../providers/app_state_provider.dart';
import '../providers/auth_provider.dart';
import '../widgets/common_widgets.dart';
import '../widgets/disclaimer_banner.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final state = context.watch<AppStateProvider>();
    final user = auth.user;
    final dash = state.dashboard;
    final lang = state.language;

    return RefreshIndicator(
      onRefresh: () async {
        await Future.wait([
          state.loadDashboard(),
          state.loadPreparations(),
          state.loadAppointments(),
          state.loadNotifications(),
        ]);
      },
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          // Welcome Hero Card
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [CivicTheme.primaryBlue, CivicTheme.midBlue, CivicTheme.accentTeal],
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 20,
              runSpacing: 16,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 660),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Ayubowan, ${user?.fullName ?? 'Citizen'} 👋',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Prepare your Sri Lankan citizen service documents, verify readiness with preliminary OCR, '
                        'and manage your simulated appointments and queue tokens in one place.',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.9),
                          fontSize: 14,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: CivicTheme.primaryBlue,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 13),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () => state.navigateTo(NavSection.services),
                      icon: const Icon(Icons.play_arrow_rounded, size: 19),
                      label: const Text('Start a Service',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(color: Colors.white.withValues(alpha: 0.5)),
                      ),
                      onPressed: () => state.navigateTo(NavSection.documents),
                      icon: const Icon(Icons.document_scanner_rounded, size: 18),
                      label: const Text('Check Documents'),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(color: Colors.white.withValues(alpha: 0.5)),
                      ),
                      onPressed: () => state.navigateTo(NavSection.appointments),
                      icon: const Icon(Icons.calendar_month_rounded, size: 18),
                      label: const Text('Book Appointment'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const DisclaimerBanner(
            text: AppConstants.independentPlatformDisclaimer,
          ),
          const SizedBox(height: 20),

          // Summary Metric Cards
          LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth >= 1000
                  ? 4
                  : (constraints.maxWidth >= 600 ? 2 : 1);
              final cardWidth = (constraints.maxWidth - (cols - 1) * 16) / cols;
              return Wrap(
                spacing: 16,
                runSpacing: 16,
                children: [
                  SizedBox(
                    width: cardWidth,
                    child: MetricStatCard(
                      title: 'Available Services',
                      value: '${dash?.totalServicesAvailable ?? state.services.length}',
                      subtitle: 'Illustrative Sri Lankan guides',
                      icon: Icons.account_balance_rounded,
                      accentColor: CivicTheme.primaryBlue,
                      onTap: () => state.navigateTo(NavSection.services),
                    ),
                  ),
                  SizedBox(
                    width: cardWidth,
                    child: MetricStatCard(
                      title: 'Ongoing Preparations',
                      value: '${dash?.ongoingPreparationsCount ?? state.preparations.length}',
                      subtitle: 'Personalized AI checklists',
                      icon: Icons.auto_awesome_rounded,
                      accentColor: CivicTheme.accentTeal,
                      onTap: () => state.navigateTo(NavSection.assistant),
                    ),
                  ),
                  SizedBox(
                    width: cardWidth,
                    child: MetricStatCard(
                      title: 'Document Readiness',
                      value: '${(dash?.averageReadinessPct ?? 0).toStringAsFixed(0)}%',
                      subtitle: '${dash?.uploadedDocumentsCount ?? state.documents.length} uploaded document(s)',
                      icon: Icons.fact_check_rounded,
                      accentColor: CivicTheme.statusSuccess,
                      onTap: () => state.navigateTo(NavSection.readiness),
                    ),
                  ),
                  SizedBox(
                    width: cardWidth,
                    child: MetricStatCard(
                      title: 'Active Queue Token',
                      value: state.activeQueueToken?.tokenNumber ?? 'None',
                      subtitle: state.activeQueueToken != null
                          ? 'ML Est: ${state.activeQueueToken!.mlPredictedWaitMins.toStringAsFixed(0)} min • ${state.activeQueueToken!.peopleAhead} ahead'
                          : 'Check in after booking',
                      icon: Icons.confirmation_number_rounded,
                      accentColor: CivicTheme.statusWarning,
                      onTap: () => state.navigateTo(NavSection.queue),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 22),

          // Active Queue Live Banner if active
          if (state.activeQueueToken != null) ...[
            Card(
              color: CivicTheme.softTealBg,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 16,
                  runSpacing: 12,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: CivicTheme.accentTeal,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(Icons.confirmation_number_rounded,
                              color: Colors.white, size: 26),
                        ),
                        const SizedBox(width: 14),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  'Live Digital Token: ${state.activeQueueToken!.tokenNumber}',
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: CivicTheme.primaryBlue,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                StatusBadge.fromStatus(state.activeQueueToken!.status),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${state.activeQueueToken!.serviceName} • ${state.activeQueueToken!.centreName}',
                              style: const TextStyle(
                                  color: CivicTheme.textSecondary, fontSize: 13),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Now Serving #${state.activeQueueToken!.currentServingNumber} • '
                              '${state.activeQueueToken!.peopleAhead} ahead • '
                              'ML Predicted Wait: ${state.activeQueueToken!.mlPredictedWaitMins.toStringAsFixed(0)} min',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: CivicTheme.accentTeal,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    FilledButton.icon(
                      onPressed: () => state.navigateTo(NavSection.queue),
                      icon: const Icon(Icons.track_changes_rounded, size: 18),
                      label: const Text('Track Live Queue'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],

          // Two-column main content
          LayoutBuilder(
            builder: (context, constraints) {
              final twoCols = constraints.maxWidth >= 900;
              final leftCol = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Ongoing Preparations
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Ongoing Service Preparations',
                                style: TextStyle(
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w700,
                                  color: CivicTheme.textPrimary,
                                ),
                              ),
                              TextButton(
                                onPressed: () =>
                                    state.navigateTo(NavSection.readiness),
                                child: const Text('View Readiness'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          if (state.preparations.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 16),
                              child: Text(
                                'No active preparations yet. Start from Government Services to build your personalized document checklist.',
                                style: TextStyle(color: CivicTheme.textSecondary),
                              ),
                            )
                          else
                            for (final prep in state.preparations.take(4))
                              Container(
                                margin: const EdgeInsets.only(bottom: 12),
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: CivicTheme.surfaceBg,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: CivicTheme.borderColor),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            prep.serviceNameFor(lang),
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 14.5,
                                            ),
                                          ),
                                        ),
                                        StatusBadge.fromStatus(prep.status),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: ClipRRect(
                                            borderRadius:
                                                BorderRadius.circular(8),
                                            child: LinearProgressIndicator(
                                              minHeight: 8,
                                              value: ((prep.readiness
                                                          ?.readinessPercentage ??
                                                      0) /
                                                  100.0),
                                              backgroundColor:
                                                  CivicTheme.borderColor,
                                              color: (prep.readiness
                                                          ?.bookingEligible ??
                                                      false)
                                                  ? CivicTheme.statusSuccess
                                                  : CivicTheme.accentTeal,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Text(
                                          '${(prep.readiness?.readinessPercentage ?? 0).toStringAsFixed(0)}%',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            color: CivicTheme.primaryBlue,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        TextButton.icon(
                                          onPressed: () => state.navigateTo(
                                            NavSection.assistant,
                                            preparationId: prep.id,
                                          ),
                                          icon: const Icon(Icons.auto_awesome,
                                              size: 15),
                                          label: const Text('Checklist'),
                                        ),
                                        TextButton.icon(
                                          onPressed: () => state.navigateTo(
                                            NavSection.documents,
                                            preparationId: prep.id,
                                          ),
                                          icon: const Icon(
                                              Icons.upload_file_rounded,
                                              size: 15),
                                          label: const Text('Upload Docs'),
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
                  const SizedBox(height: 16),
                  // Upcoming Appointments
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Upcoming Simulated Appointments',
                                style: TextStyle(
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w700,
                                  color: CivicTheme.textPrimary,
                                ),
                              ),
                              TextButton(
                                onPressed: () =>
                                    state.navigateTo(NavSection.appointments),
                                child: const Text('Manage'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          if ((dash?.upcomingAppointments ?? []).isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 14),
                              child: Text(
                                'No upcoming simulated appointments scheduled.',
                                style: TextStyle(color: CivicTheme.textSecondary),
                              ),
                            )
                          else
                            for (final appt in dash!.upcomingAppointments)
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: CivicTheme.softBlueBg,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Icon(Icons.event_available_rounded,
                                      color: CivicTheme.primaryBlue),
                                ),
                                title: Text(
                                  '${appt.serviceName} (${appt.referenceNumber})',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700, fontSize: 14),
                                ),
                                subtitle: Text(
                                  '${appt.scheduledDate} • ${appt.scheduledStartTime}–${appt.scheduledEndTime}\n${appt.centreName}',
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                                trailing: StatusBadge.fromStatus(appt.status),
                              ),
                        ],
                      ),
                    ),
                  ),
                ],
              );

              final rightCol = Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Recent Notifications',
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w700,
                              color: CivicTheme.textPrimary,
                            ),
                          ),
                          TextButton(
                            onPressed: () =>
                                state.navigateTo(NavSection.notifications),
                            child: const Text('View All'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (state.notifications.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 20),
                          child: Text(
                            'No notifications yet.',
                            style: TextStyle(color: CivicTheme.textSecondary),
                          ),
                        )
                      else
                        for (final n in state.notifications.take(6))
                          Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: n.isRead
                                  ? CivicTheme.cardWhite
                                  : CivicTheme.softBlueBg,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: CivicTheme.borderColor),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.notifications_active_outlined,
                                      size: 16,
                                      color: n.isRead
                                          ? CivicTheme.textSecondary
                                          : CivicTheme.primaryBlue,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        n.title,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  n.message,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: CivicTheme.textSecondary,
                                    height: 1.35,
                                  ),
                                ),
                              ],
                            ),
                          ),
                    ],
                  ),
                ),
              );

              if (twoCols) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 7, child: leftCol),
                    const SizedBox(width: 18),
                    Expanded(flex: 5, child: rightCol),
                  ],
                );
              }
              return Column(
                children: [
                  leftCol,
                  const SizedBox(height: 18),
                  rightCol,
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
