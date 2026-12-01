import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../models/models.dart';
import '../providers/app_state_provider.dart';
import '../widgets/common_widgets.dart';
import '../widgets/disclaimer_banner.dart';

class AssistantScreen extends StatefulWidget {
  const AssistantScreen({super.key});

  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen> {
  final Map<int, String> _answersByQuestionId = {};
  final _freeformCtrl = TextEditingController();
  bool _submitting = false;
  int? _loadedPrepId;

  @override
  void dispose() {
    _freeformCtrl.dispose();
    super.dispose();
  }

  void _syncAnswersFromPrep(PreparationModel prep, ServiceModel service) {
    if (_loadedPrepId == prep.id) return;
    _loadedPrepId = prep.id;
    _answersByQuestionId.clear();
    for (final q in service.questions) {
      if (q.options.isNotEmpty) {
        _answersByQuestionId[q.id] = q.options.first['value'].toString();
      }
    }
    for (final r in prep.responses) {
      final qid = r['question_id'] as int?;
      final ans = r['answer_text']?.toString();
      if (qid != null && ans != null) {
        _answersByQuestionId[qid] = ans;
      }
    }
  }

  Future<void> _generateChecklist(
      PreparationModel prep, ServiceModel service) async {
    setState(() => _submitting = true);
    try {
      final answers = service.questions
          .map((q) => {
                'question_id': q.id,
                'answer_text': _answersByQuestionId[q.id] ??
                    (q.options.isNotEmpty ? q.options.first['value'] : 'yes'),
              })
          .toList();

      await context.read<AppStateProvider>().submitAssistantAnswers(
            preparationId: prep.id,
            answers: answers,
            freeformNote: _freeformCtrl.text.trim().isEmpty
                ? null
                : _freeformCtrl.text.trim(),
          );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'Personalized document checklist generated from verified internal rules!'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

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
            title: 'AI-Powered Service Assistant',
            subtitle:
                'Answer a few quick questions in English, සිංහල, or தமிழ் to build your personalized document checklist.',
          ),
          const SizedBox(height: 18),
          EmptyStateCard(
            icon: Icons.auto_awesome_rounded,
            title: 'Select a Service to Start',
            description:
                'Choose one of the 5 illustrative Sri Lankan citizen services to launch your AI-assisted preparation.',
            actionLabel: 'Browse Government Services',
            onAction: () => state.navigateTo(NavSection.services),
          ),
        ],
      );
    }

    final service = state.services.firstWhere(
      (s) => s.id == prep.serviceId,
      orElse: () => state.services.first,
    );
    _syncAnswersFromPrep(prep, service);

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        SectionHeader(
          title: 'AI Service Assistant',
          subtitle:
              'Rule-grounded citizen guidance powered by Gemini API + Sri Lankan NLP dataset (never invents official requirements).',
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (state.preparations.length > 1)
                Container(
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
                      onChanged: (val) {
                        if (val != null) {
                          _loadedPrepId = null;
                          state.selectPreparation(val);
                        }
                      },
                    ),
                  ),
                ),
              const SizedBox(width: 10),
              OutlinedButton.icon(
                onPressed: () => state.navigateTo(NavSection.services),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('New Service'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const DisclaimerBanner(
          text:
              'Source-of-Truth Guarantee: CivicEase uses an internally maintained requirements dataset and deterministic rules to select required documents. AI only interprets your answers and explains next steps—it never invents official requirements.',
          icon: Icons.verified_user_outlined,
        ),
        const SizedBox(height: 20),

        // Dynamic Questions Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: CivicTheme.softTealBg,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.question_answer_rounded,
                          color: CivicTheme.accentTeal),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            service.nameFor(lang),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const Text(
                            'Answer the dynamic questions below to tailor your document checklist.',
                            style: TextStyle(
                              fontSize: 13,
                              color: CivicTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                for (final q in service.questions) ...[
                  Text(
                    q.questionFor(lang),
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: CivicTheme.textPrimary,
                    ),
                  ),
                  if (q.helpTextEn != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      q.helpTextEn!,
                      style: const TextStyle(
                          fontSize: 12, color: CivicTheme.textSecondary),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: q.options.map((opt) {
                      final val = opt['value'].toString();
                      final selected = _answersByQuestionId[q.id] == val;
                      return ChoiceChip(
                        label: Text(q.optionLabel(opt, lang)),
                        selected: selected,
                        selectedColor: CivicTheme.softTealBg,
                        labelStyle: TextStyle(
                          color: selected
                              ? CivicTheme.primaryBlue
                              : CivicTheme.textPrimary,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                        ),
                        onSelected: (_) =>
                            setState(() => _answersByQuestionId[q.id] = val),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                ],
                TextField(
                  controller: _freeformCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText:
                        'Additional details (Optional — English, සිංහල, or தமிழ்)',
                    hintText:
                        'E.g., "I moved to a rented house in Kandy" or "Applying for overseas attestation"',
                    prefixIcon: Icon(Icons.chat_bubble_outline_rounded),
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: _submitting
                      ? null
                      : () => _generateChecklist(prep, service),
                  icon: _submitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.auto_awesome_rounded, size: 19),
                  label: Text(_submitting
                      ? 'Generating Personalized Checklist...'
                      : 'Generate Personalized Checklist & Guidance'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),

        // AI Explanation & Next-Step Guidance Card
        if (prep.aiSummary != null && prep.aiSummary!.isNotEmpty) ...[
          Card(
            color: const Color(0xFFF0FAF9),
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.auto_awesome_rounded,
                              color: CivicTheme.accentTeal),
                          SizedBox(width: 8),
                          Text(
                            'Personalized Guidance & Next Steps',
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: CivicTheme.primaryBlue,
                            ),
                          ),
                        ],
                      ),
                      if (prep.aiProviderUsed != null)
                        StatusBadge(
                          label: prep.aiProviderUsed!,
                          color: CivicTheme.accentTeal,
                          bgColor: Colors.white,
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    prep.aiSummary!,
                    style: const TextStyle(
                      fontSize: 14,
                      color: CivicTheme.textPrimary,
                      height: 1.5,
                    ),
                  ),
                  if (prep.aiNextSteps.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    const Text(
                      'Recommended Next Steps:',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: CivicTheme.primaryBlue,
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (int i = 0; i < prep.aiNextSteps.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${i + 1}. ',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: CivicTheme.accentTeal,
                              ),
                            ),
                            Expanded(
                              child: Text(
                                prep.aiNextSteps[i],
                                style: const TextStyle(fontSize: 13.5, height: 1.4),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
        ],

        // Personalized Checklist Table/Cards
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Your Personalized Checklist (${prep.checklistItems.length} items)',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Wrap(
                      spacing: 10,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => state.navigateTo(
                            NavSection.documents,
                            preparationId: prep.id,
                          ),
                          icon: const Icon(Icons.document_scanner_rounded,
                              size: 17),
                          label: const Text('Upload & Run OCR'),
                        ),
                        FilledButton.icon(
                          onPressed: () => state.navigateTo(
                            NavSection.readiness,
                            preparationId: prep.id,
                          ),
                          icon: const Icon(Icons.fact_check_rounded, size: 17),
                          label: const Text('View Visit Readiness'),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                for (final item in prep.checklistItems)
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: CivicTheme.surfaceBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: CivicTheme.borderColor),
                    ),
                    child: Row(
                      children: [
                        Checkbox(
                          value: item.status == 'completed',
                          activeColor: CivicTheme.statusSuccess,
                          onChanged: (checked) async {
                            await state.updateChecklistStatus(
                              preparationId: prep.id,
                              itemId: item.id,
                              status: (checked ?? false) ? 'completed' : 'pending',
                            );
                          },
                        ),
                        const SizedBox(width: 6),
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
                              const SizedBox(height: 3),
                              Text(
                                item.descriptionEn,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: CivicTheme.textSecondary,
                                ),
                              ),
                              if (item.documentFilename != null) ...[
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 8,
                                  children: [
                                    StatusBadge(
                                      label: 'File: ${item.documentFilename}',
                                    ),
                                    if (item.ocrStatus != null)
                                      StatusBadge.fromStatus(
                                          'OCR: ${item.ocrStatus}'),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        StatusBadge.fromStatus(item.status),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
