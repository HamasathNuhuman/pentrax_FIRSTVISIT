import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../providers/app_state_provider.dart';
import '../widgets/common_widgets.dart';
import '../widgets/disclaimer_banner.dart';

class ReadinessScreen extends StatelessWidget {
  const ReadinessScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppStateProvider>();
    final lang = state.language;
    final prep = state.selectedPreparation;

    if (prep == null) {
      return ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const SectionHeader(
            title: 'Smart Visit Readiness',
            subtitle:
                'Track your checklist progress, resolve missing items, and unlock simulated appointment booking.',
          ),
          const SizedBox(height: 18),
          EmptyStateCard(
            icon: Icons.fact_check_rounded,
            title: 'No Service Preparation Active',
            description:
                'Start a service from Government Services and generate your personalized checklist to see your Visit Readiness score.',
            actionLabel: 'Explore Government Services',
            onAction: () => state.navigateTo(NavSection.services),
          ),
        ],
      );
    }

    final readiness = prep.readiness;
    final pct = readiness?.readinessPercentage ?? 0.0;
    final threshold = readiness?.thresholdPercentage ?? 65;
    final eligible = readiness?.bookingEligible ?? false;

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        SectionHeader(
          title: 'Smart Visit Readiness',
          subtitle:
              'Complete your checklist items to meet the booking readiness threshold and avoid wasted trips.',
          trailing: state.preparations.length > 1
              ? Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: CivicTheme.cardWhite,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: CivicTheme.borderColor),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<int>(
                      value: prep.id,
                      items: state.preparations
                          .map((p) => DropdownMenuItem(
                                value: p.id,
                                child: Text(p.serviceNameFor(lang)),
                              ))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) state.selectPreparation(v);
                      },
                    ),
                  ),
                )
              : null,
        ),
        const SizedBox(height: 20),

        // Readiness Score Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Wrap(
              spacing: 28,
              runSpacing: 20,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 132,
                  height: 132,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CircularProgressIndicator(
                        value: (pct / 100.0).clamp(0.0, 1.0),
                        strokeWidth: 12,
                        backgroundColor: CivicTheme.borderColor,
                        color: eligible
                            ? CivicTheme.statusSuccess
                            : CivicTheme.accentTeal,
                      ),
                      Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${pct.toStringAsFixed(0)}%',
                              style: const TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                color: CivicTheme.primaryBlue,
                              ),
                            ),
                            const Text(
                              'Ready',
                              style: TextStyle(
                                fontSize: 12,
                                color: CivicTheme.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 10,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            prep.serviceNameFor(lang),
                            style: const TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          StatusBadge.fromStatus(
                            eligible ? 'Eligible' : 'Not Eligible',
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${readiness?.completedRequired ?? 0} of ${readiness?.totalRequired ?? 0} required checklist items completed '
                        '(Minimum booking threshold: $threshold%).',
                        style: const TextStyle(
                          fontSize: 14,
                          color: CivicTheme.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          FilledButton.icon(
                            onPressed: eligible
                                ? () => state.navigateTo(
                                      NavSection.appointments,
                                      preparationId: prep.id,
                                    )
                                : null,
                            icon: const Icon(Icons.calendar_month_rounded,
                                size: 18),
                            label: Text(eligible
                                ? 'Book Simulated Appointment'
                                : 'Reach $threshold% to Unlock Booking'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => state.navigateTo(
                              NavSection.documents,
                              preparationId: prep.id,
                            ),
                            icon: const Icon(Icons.upload_file_rounded,
                                size: 18),
                            label: const Text('Upload Missing Documents'),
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
        const SizedBox(height: 18),

        // Recommendations
        if ((readiness?.recommendations ?? []).isNotEmpty) ...[
          Card(
            color: CivicTheme.softBlueBg,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.lightbulb_outline_rounded,
                          color: CivicTheme.primaryBlue),
                      SizedBox(width: 8),
                      Text(
                        'Smart Readiness Recommendations',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: CivicTheme.primaryBlue,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  for (final rec in readiness!.recommendations)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('• ',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: CivicTheme.accentTeal)),
                          Expanded(
                            child: Text(
                              rec,
                              style: const TextStyle(
                                fontSize: 13.5,
                                color: CivicTheme.textPrimary,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
        ],

        // Interactive Checklist Manager
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Update Checklist Status',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Mark documents as Completed once you have verified your physical originals and preliminary OCR checks.',
                  style: TextStyle(fontSize: 13, color: CivicTheme.textSecondary),
                ),
                const SizedBox(height: 14),
                for (final item in prep.checklistItems)
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: item.status == 'completed'
                          ? CivicTheme.statusSuccessBg
                          : CivicTheme.surfaceBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: item.status == 'completed'
                            ? CivicTheme.statusSuccess.withValues(alpha: 0.35)
                            : CivicTheme.borderColor,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          item.status == 'completed'
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked_rounded,
                          color: item.status == 'completed'
                              ? CivicTheme.statusSuccess
                              : CivicTheme.textSecondary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.titleFor(lang),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14.5,
                                ),
                              ),
                              if (item.ocrStatus != null)
                                Text(
                                  'OCR Status: ${item.ocrStatus} (${item.documentFilename ?? ''})',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: CivicTheme.textSecondary,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        DropdownButton<String>(
                          value: item.status,
                          underline: const SizedBox(),
                          items: const [
                            DropdownMenuItem(
                                value: 'pending', child: Text('Pending')),
                            DropdownMenuItem(
                                value: 'in_progress',
                                child: Text('In Progress')),
                            DropdownMenuItem(
                                value: 'needs_review',
                                child: Text('Needs Review')),
                            DropdownMenuItem(
                                value: 'completed', child: Text('Completed')),
                          ],
                          onChanged: (val) async {
                            if (val == null) return;
                            await state.updateChecklistStatus(
                              preparationId: prep.id,
                              itemId: item.id,
                              status: val,
                            );
                          },
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        const DisclaimerBanner(
          text:
              'Visit Readiness helps you organize sample requirements ahead of time, but final eligibility is determined by the official Sri Lankan authority.',
        ),
      ],
    );
  }
}
