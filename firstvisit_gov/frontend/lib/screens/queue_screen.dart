import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../providers/app_state_provider.dart';
import '../widgets/common_widgets.dart';
import '../widgets/disclaimer_banner.dart';

class QueueScreen extends StatefulWidget {
  const QueueScreen({super.key});

  @override
  State<QueueScreen> createState() => _QueueScreenState();
}

class _QueueScreenState extends State<QueueScreen> {
  bool _stepping = false;

  // Interactive ML Random Forest Waiting-Time Predictor state
  String _mlCategory = 'Identity & Civil Registration';
  double _mlHour = 10;
  int _mlDayOfWeek = 0;
  double _mlPeopleWaiting = 10;
  double _mlCounters = 4;
  double _mlAvgDuration = 14;
  bool _mlBusy = false;
  Map<String, dynamic>? _mlResult;

  Future<void> _predictCustomWait() async {
    setState(() => _mlBusy = true);
    try {
      final res = await context.read<AppStateProvider>().predictWaitTime(
            serviceCategory: _mlCategory,
            timeOfDayHour: _mlHour.round(),
            dayOfWeek: _mlDayOfWeek,
            peopleWaiting: _mlPeopleWaiting.round(),
            activeCounters: _mlCounters.round(),
            avgServiceDurationMins: _mlAvgDuration,
          );
      if (mounted) setState(() => _mlResult = res);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('ML prediction error: $e')));
      }
    } finally {
      if (mounted) setState(() => _mlBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppStateProvider>();
    final token = state.activeQueueToken;
    final metrics = state.mlMetrics;

    final eligibleAppointments = state.appointments
        .where((a) => ['booked', 'rescheduled'].contains(a.status))
        .toList();

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SectionHeader(
          title: 'Digital Queue Tracking & ML Wait Prediction',
          subtitle:
              'Real-time WebSocket digital queue updates paired with an actual Scikit-learn Random Forest Regression waiting-time predictor.',
        ),
        const SizedBox(height: 14),
        const DisclaimerBanner(
          text:
              'Queue progression is simulated for citizen demonstration (no government portal integration). '
              'Waiting times below clearly distinguish Simulated Queue Estimates from Actual Machine Learning (Random Forest Regression) Predictions.',
        ),
        const SizedBox(height: 20),

        if (token == null) ...[
          if (eligibleAppointments.isEmpty)
            EmptyStateCard(
              icon: Icons.confirmation_number_rounded,
              title: 'No Active Queue Token',
              description:
                  'Book a simulated appointment first, then tap "Simulated Check-In" to generate your unique digital queue token and track live updates over WebSockets.',
              actionLabel: 'Go to Appointments',
              onAction: () => state.navigateTo(NavSection.appointments),
            )
          else
            Card(
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Ready for Simulated Check-In',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Select one of your booked simulated appointments below to receive your live digital queue token.',
                      style: TextStyle(color: CivicTheme.textSecondary),
                    ),
                    const SizedBox(height: 14),
                    for (final appt in eligibleAppointments)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: CivicTheme.softTealBg,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.qr_code_scanner_rounded,
                              color: CivicTheme.accentTeal),
                        ),
                        title: Text(
                            '${appt.serviceName} (${appt.referenceNumber})',
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(
                            '${appt.scheduledDate} • ${appt.scheduledStartTime} • ${appt.centreName}'),
                        trailing: FilledButton.icon(
                          onPressed: () async {
                            await state.checkInAppointment(appt.id);
                          },
                          icon: const Icon(Icons.login_rounded, size: 17),
                          label: const Text('Check In Now'),
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ] else ...[
          // Live Digital Queue Token Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 16,
                    runSpacing: 12,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: const BoxDecoration(
                                  color: CivicTheme.statusSuccess,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Text(
                                'LIVE WEBSOCKET QUEUE STREAM',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: CivicTheme.accentTeal,
                                  letterSpacing: 0.7,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Token ${token.tokenNumber}',
                            style: const TextStyle(
                              fontSize: 34,
                              fontWeight: FontWeight.w900,
                              color: CivicTheme.primaryBlue,
                              letterSpacing: -0.6,
                            ),
                          ),
                          Text(
                            '${token.serviceName} • ${token.centreName}',
                            style: const TextStyle(
                              fontSize: 14,
                              color: CivicTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          StatusBadge.fromStatus(token.status.toUpperCase()),
                          FilledButton.icon(
                            onPressed: _stepping
                                ? null
                                : () async {
                                    setState(() => _stepping = true);
                                    try {
                                      await state.simulateNextQueueStep(token.id);
                                    } finally {
                                      if (mounted) {
                                        setState(() => _stepping = false);
                                      }
                                    }
                                  },
                            icon: const Icon(Icons.fast_forward_rounded, size: 18),
                            label: Text(
                              token.status == 'serving'
                                  ? 'Complete Simulated Visit'
                                  : 'Advance Simulated Step',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  if (token.status == 'serving')
                    const DisclaimerBanner(
                      text:
                          'IT IS YOUR TURN NOW! Your digital token is being called. Please proceed to the counter with your prepared originals.',
                      icon: Icons.campaign_rounded,
                    )
                  else if (token.status == 'approaching')
                    DisclaimerBanner(
                      text:
                          'YOUR TURN IS APPROACHING! Only ${token.peopleAhead} person(s) ahead of you. Please stay close to the counter area.',
                      icon: Icons.notifications_active_rounded,
                      warningStyle: true,
                    ),

                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Queue Progress',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        '${token.queueProgressPct.toStringAsFixed(0)}%',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: CivicTheme.primaryBlue,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: LinearProgressIndicator(
                      minHeight: 12,
                      value: (token.queueProgressPct / 100.0).clamp(0.0, 1.0),
                      backgroundColor: CivicTheme.borderColor,
                      color: token.status == 'serving'
                          ? CivicTheme.statusSuccess
                          : CivicTheme.accentTeal,
                    ),
                  ),
                  const SizedBox(height: 20),

                  // 4 Queue Stat Boxes clearly separating Simulated Queue vs Actual ML Prediction
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final cols = constraints.maxWidth >= 820 ? 4 : 2;
                      final w = (constraints.maxWidth - (cols - 1) * 14) / cols;
                      return Wrap(
                        spacing: 14,
                        runSpacing: 14,
                        children: [
                          SizedBox(
                            width: w,
                            child: _QueueMetricTile(
                              label: 'Current Serving #',
                              value: '#${token.currentServingNumber}',
                              caption: 'Your sequence: #${token.tokenSequenceNumber}',
                              bg: CivicTheme.surfaceBg,
                              accent: CivicTheme.primaryBlue,
                            ),
                          ),
                          SizedBox(
                            width: w,
                            child: _QueueMetricTile(
                              label: 'People Ahead',
                              value: '${token.peopleAhead}',
                              caption: '${token.activeCounters} simulated counters active',
                              bg: CivicTheme.surfaceBg,
                              accent: CivicTheme.primaryBlue,
                            ),
                          ),
                          SizedBox(
                            width: w,
                            child: _QueueMetricTile(
                              label: 'Simulated Queue Estimate',
                              value: '${token.simulatedWaitMins.toStringAsFixed(1)} min',
                              caption: 'Formula-based queue simulation',
                              bg: CivicTheme.softBlueBg,
                              accent: CivicTheme.midBlue,
                            ),
                          ),
                          SizedBox(
                            width: w,
                            child: _QueueMetricTile(
                              label: 'Actual ML Wait Prediction',
                              value: '${token.mlPredictedWaitMins.toStringAsFixed(1)} min',
                              caption:
                                  'Random Forest (MAE ${token.mlModelMae}m, RMSE ${token.mlModelRmse}m)',
                              bg: CivicTheme.softTealBg,
                              accent: CivicTheme.accentTeal,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  Text(
                    '• ${token.simulationNote}\n• ${token.mlPredictionNote}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: CivicTheme.textSecondary,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],

        const SizedBox(height: 22),

        // Machine Learning Waiting-Time Model Card & Interactive Predictor
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ML Waiting-Time Predictor (Scikit-learn Random Forest Regression)',
                          style: TextStyle(
                              fontSize: 17.5, fontWeight: FontWeight.w800),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Test real ML waiting-time predictions using service category, time of day, day of week, queue length, counters, and average service duration.',
                          style: TextStyle(
                              fontSize: 13, color: CivicTheme.textSecondary),
                        ),
                      ],
                    ),
                    if (metrics != null)
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          StatusBadge(
                            label: 'MAE: ${metrics.mae} min',
                            color: CivicTheme.primaryBlue,
                            bgColor: CivicTheme.softBlueBg,
                          ),
                          StatusBadge(
                            label: 'RMSE: ${metrics.rmse} min',
                            color: CivicTheme.accentTeal,
                            bgColor: CivicTheme.softTealBg,
                          ),
                          StatusBadge(
                            label: 'R²: ${metrics.r2Score}',
                            color: CivicTheme.statusSuccess,
                            bgColor: CivicTheme.statusSuccessBg,
                          ),
                        ],
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 16,
                  runSpacing: 14,
                  children: [
                    SizedBox(
                      width: 280,
                      child: DropdownButtonFormField<String>(
                        initialValue: _mlCategory,
                        decoration:
                            const InputDecoration(labelText: 'Service Category'),
                        items: (metrics?.supportedCategories ??
                                const [
                                  'Identity & Civil Registration',
                                  'Civil Registration',
                                  'Travel & Immigration',
                                  'Transport & Licensing',
                                  'Administrative & Certification',
                                ])
                            .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _mlCategory = v);
                        },
                      ),
                    ),
                    SizedBox(
                      width: 190,
                      child: DropdownButtonFormField<int>(
                        initialValue: _mlDayOfWeek,
                        decoration:
                            const InputDecoration(labelText: 'Day of Week'),
                        items: const [
                          DropdownMenuItem(value: 0, child: Text('Monday')),
                          DropdownMenuItem(value: 1, child: Text('Tuesday')),
                          DropdownMenuItem(value: 2, child: Text('Wednesday')),
                          DropdownMenuItem(value: 3, child: Text('Thursday')),
                          DropdownMenuItem(value: 4, child: Text('Friday')),
                          DropdownMenuItem(value: 5, child: Text('Saturday')),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _mlDayOfWeek = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 24,
                  runSpacing: 12,
                  children: [
                    SizedBox(
                      width: 240,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Time of Day: ${_mlHour.round()}:00',
                              style: const TextStyle(fontWeight: FontWeight.w600)),
                          Slider(
                            min: 8,
                            max: 16,
                            divisions: 8,
                            value: _mlHour,
                            onChanged: (v) => setState(() => _mlHour = v),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: 240,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('People Waiting: ${_mlPeopleWaiting.round()}',
                              style: const TextStyle(fontWeight: FontWeight.w600)),
                          Slider(
                            min: 1,
                            max: 40,
                            divisions: 39,
                            value: _mlPeopleWaiting,
                            onChanged: (v) =>
                                setState(() => _mlPeopleWaiting = v),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: 240,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Active Counters: ${_mlCounters.round()}',
                              style: const TextStyle(fontWeight: FontWeight.w600)),
                          Slider(
                            min: 1,
                            max: 8,
                            divisions: 7,
                            value: _mlCounters,
                            onChanged: (v) => setState(() => _mlCounters = v),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: 240,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                              'Avg Service Duration: ${_mlAvgDuration.round()} min',
                              style: const TextStyle(fontWeight: FontWeight.w600)),
                          Slider(
                            min: 5,
                            max: 30,
                            divisions: 25,
                            value: _mlAvgDuration,
                            onChanged: (v) => setState(() => _mlAvgDuration = v),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    FilledButton.icon(
                      onPressed: _mlBusy ? null : _predictCustomWait,
                      icon: const Icon(Icons.analytics_rounded, size: 18),
                      label: Text(_mlBusy
                          ? 'Running Random Forest Model...'
                          : 'Predict Waiting Time (ML)'),
                    ),
                    if (_mlResult != null) ...[
                      const SizedBox(width: 18),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 10),
                        decoration: BoxDecoration(
                          color: CivicTheme.softTealBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                              color: CivicTheme.accentTeal.withValues(alpha: 0.3)),
                        ),
                        child: Text(
                          'Predicted Wait: ${_mlResult!['predicted_wait_mins']} minutes (${_mlResult!['model_version']})',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: CivicTheme.primaryBlue,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _QueueMetricTile extends StatelessWidget {
  final String label;
  final String value;
  final String caption;
  final Color bg;
  final Color accent;

  const _QueueMetricTile({
    required this.label,
    required this.value,
    required this.caption,
    required this.bg,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: CivicTheme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: accent,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w900,
              color: CivicTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            caption,
            style: const TextStyle(
              fontSize: 11.5,
              color: CivicTheme.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
