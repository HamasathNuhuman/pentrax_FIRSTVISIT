import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/constants.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../providers/app_state_provider.dart';
import '../widgets/common_widgets.dart';
import '../widgets/disclaimer_banner.dart';

class ServicesScreen extends StatefulWidget {
  const ServicesScreen({super.key});

  @override
  State<ServicesScreen> createState() => _ServicesScreenState();
}

class _ServicesScreenState extends State<ServicesScreen> {
  String _search = '';
  String _selectedCategory = 'All';
  int? _startingServiceId;

  Future<void> _startPrep(ServiceModel service) async {
    setState(() => _startingServiceId = service.id);
    try {
      final state = context.read<AppStateProvider>();
      final prep = await state.startServicePreparation(service.id);
      if (mounted) {
        state.navigateTo(NavSection.assistant, preparationId: prep.id);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Started preparation for ${service.nameEn}. Answer the assistant questions to personalize your checklist.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _startingServiceId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppStateProvider>();
    final lang = state.language;
    final services = state.services;

    final categories = <String>{'All', ...services.map((s) => s.category)}.toList();
    final filtered = services.where((s) {
      final matchCat = _selectedCategory == 'All' || s.category == _selectedCategory;
      final q = _search.trim().toLowerCase();
      final matchSearch = q.isEmpty ||
          s.nameEn.toLowerCase().contains(q) ||
          s.nameSi.toLowerCase().contains(q) ||
          s.nameTa.toLowerCase().contains(q) ||
          s.descriptionEn.toLowerCase().contains(q);
      return matchCat && matchSearch;
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SectionHeader(
          title: 'Government Service Directory',
          subtitle:
              'Illustrative Sri Lankan citizen service preparation guides. Always verify official requirements via relevant government authorities.',
        ),
        const SizedBox(height: 14),
        const DisclaimerBanner(
          text: AppConstants.independentPlatformDisclaimer,
        ),
        const SizedBox(height: 18),

        // Search + Category Filter
        Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 340,
              child: TextField(
                decoration: const InputDecoration(
                  hintText: 'Search services (NIC, Passport, Driving Licence...)',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
                onChanged: (val) => setState(() => _search = val),
              ),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: categories
                  .map(
                    (cat) => ChoiceChip(
                      label: Text(cat),
                      selected: _selectedCategory == cat,
                      selectedColor: CivicTheme.softTealBg,
                      onSelected: (_) => setState(() => _selectedCategory = cat),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
        const SizedBox(height: 20),

        for (final svc in filtered)
          Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: CivicTheme.softBlueBg,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            mapServiceIcon(svc.iconName),
                            color: CivicTheme.primaryBlue,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 10,
                                runSpacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    svc.nameFor(lang),
                                    style: const TextStyle(
                                      fontSize: 19,
                                      fontWeight: FontWeight.w800,
                                      color: CivicTheme.textPrimary,
                                    ),
                                  ),
                                  StatusBadge(
                                    label: svc.category,
                                    color: CivicTheme.accentTeal,
                                    bgColor: CivicTheme.softTealBg,
                                  ),
                                  StatusBadge(
                                    label: '~${svc.estimatedDurationMins} min avg counter time',
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                svc.descriptionFor(lang),
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: CivicTheme.textSecondary,
                                  height: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        FilledButton.icon(
                          onPressed: _startingServiceId == svc.id
                              ? null
                              : () => _startPrep(svc),
                          icon: _startingServiceId == svc.id
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.auto_awesome_rounded, size: 18),
                          label: const Text('Start Preparation'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    const Divider(),
                    const SizedBox(height: 14),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final wide = constraints.maxWidth >= 720;
                        final stepsWidget = Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Illustrative Preparation Steps',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                                color: CivicTheme.primaryBlue,
                              ),
                            ),
                            const SizedBox(height: 8),
                            for (int i = 0; i < svc.preparationSteps.length; i++)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: 22,
                                      height: 22,
                                      alignment: Alignment.center,
                                      decoration: const BoxDecoration(
                                        color: CivicTheme.softTealBg,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Text(
                                        '${i + 1}',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: CivicTheme.accentTeal,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        svc.preparationSteps[i],
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: CivicTheme.textPrimary,
                                          height: 1.4,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        );

                        final reqsWidget = Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Sample Document Requirements',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                                color: CivicTheme.primaryBlue,
                              ),
                            ),
                            const SizedBox(height: 8),
                            for (final req in svc.requirements)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(
                                      req.isMandatory
                                          ? Icons.check_circle_rounded
                                          : Icons.help_outline_rounded,
                                      size: 16,
                                      color: req.isMandatory
                                          ? CivicTheme.accentTeal
                                          : CivicTheme.statusWarning,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        '${req.titleFor(lang)}${req.isMandatory ? '' : ' (Conditional)'}',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: CivicTheme.textPrimary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        );

                        if (wide) {
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(flex: 6, child: stepsWidget),
                              const SizedBox(width: 24),
                              Expanded(flex: 5, child: reqsWidget),
                            ],
                          );
                        }
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            stepsWidget,
                            const SizedBox(height: 14),
                            reqsWidget,
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 14),
                    DisclaimerBanner(
                      text: svc.officialSourceHint,
                      icon: Icons.gavel_rounded,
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
