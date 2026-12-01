import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/constants.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../providers/app_state_provider.dart';
import '../widgets/common_widgets.dart';
import '../widgets/disclaimer_banner.dart';

class AppointmentsScreen extends StatefulWidget {
  const AppointmentsScreen({super.key});

  @override
  State<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends State<AppointmentsScreen> {
  int? _selectedServiceId;
  int? _selectedCentreId;
  String? _selectedDate;
  int? _selectedSlotId;
  final _notesCtrl = TextEditingController();

  List<AppointmentSlotModel> _slots = [];
  bool _loadingSlots = false;
  bool _booking = false;

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSlots() async {
    if (_selectedServiceId == null || _selectedCentreId == null) return;
    setState(() {
      _loadingSlots = true;
      _selectedSlotId = null;
    });
    try {
      final fetched = await context.read<AppStateProvider>().fetchSlots(
            serviceId: _selectedServiceId!,
            centreId: _selectedCentreId!,
          );
      if (mounted) {
        final dates = fetched.map((s) => s.slotDate).toSet().toList()..sort();
        setState(() {
          _slots = fetched;
          if (_selectedDate == null || !dates.contains(_selectedDate)) {
            _selectedDate = dates.isNotEmpty ? dates.first : null;
          }
        });
      }
    } finally {
      if (mounted) setState(() => _loadingSlots = false);
    }
  }

  Future<void> _book() async {
    if (_selectedServiceId == null ||
        _selectedCentreId == null ||
        _selectedSlotId == null) {
      return;
    }
    setState(() => _booking = true);
    try {
      final state = context.read<AppStateProvider>();
      final matchingPrep = state.preparations
          .where((p) => p.serviceId == _selectedServiceId)
          .toList();
      final appt = await state.bookAppointment(
        serviceId: _selectedServiceId!,
        centreId: _selectedCentreId!,
        slotId: _selectedSlotId!,
        preparationId: matchingPrep.isNotEmpty ? matchingPrep.first.id : null,
        notes: _notesCtrl.text.trim(),
      );
      if (mounted) {
        _notesCtrl.clear();
        await _loadSlots();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Simulated appointment booked! Ref: ${appt.referenceNumber}. Automatic 24h, 1h & 15m reminders scheduled.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _booking = false);
    }
  }

  Future<void> _showRescheduleDialog(AppointmentModel appt) async {
    final state = context.read<AppStateProvider>();
    final slots = await state.fetchSlots(
      serviceId: appt.serviceId,
      centreId: appt.centreId,
    );
    final available = slots
        .where((s) => s.isAvailable && s.id != appt.slotId)
        .toList();
    if (!mounted) return;
    if (available.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No alternative available slots found.')),
      );
      return;
    }

    int chosenSlotId = available.first.id;
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: Text('Reschedule ${appt.referenceNumber}'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${appt.serviceName} at ${appt.centreName}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: chosenSlotId,
                  decoration: const InputDecoration(labelText: 'New Date & Time Slot'),
                  items: available
                      .take(25)
                      .map((s) => DropdownMenuItem(
                            value: s.id,
                            child: Text(
                                '${s.slotDate} • ${s.startTime}–${s.endTime} (${s.remainingCapacity} left)'),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => chosenSlotId = v);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                try {
                  await state.rescheduleAppointment(
                    appointmentId: appt.id,
                    newSlotId: chosenSlotId,
                  );
                  if (ctx.mounted) {
                    Navigator.of(ctx).pop();
                  }
                  messenger.showSnackBar(
                    const SnackBar(
                      content: Text(
                          'Appointment rescheduled! Outdated reminders cancelled and new reminders scheduled.'),
                    ),
                  );
                } catch (e) {
                  messenger.showSnackBar(SnackBar(content: Text('$e')));
                }
              },
              child: const Text('Confirm Reschedule'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _checkIn(AppointmentModel appt) async {
    try {
      final state = context.read<AppStateProvider>();
      final token = await state.checkInAppointment(appt.id);
      if (mounted) {
        state.navigateTo(NavSection.queue);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                'Simulated check-in complete! Your digital token is ${token.tokenNumber}.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppStateProvider>();
    final lang = state.language;
    final services = state.services;
    final centres = state.centres;

    // Pre-select from selectedPreparation if not set
    if (_selectedServiceId == null && services.isNotEmpty) {
      _selectedServiceId =
          state.selectedPreparation?.serviceId ?? services.first.id;
    }

    ServiceModel? selectedService;
    for (final s in services) {
      if (s.id == _selectedServiceId) selectedService = s;
    }

    final supportedCentres = selectedService == null
        ? centres
        : centres
            .where((c) => c.supportedServiceSlugs.contains(selectedService!.slug))
            .toList();

    if (_selectedCentreId == null && supportedCentres.isNotEmpty) {
      _selectedCentreId = supportedCentres.first.id;
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadSlots());
    } else if (_selectedCentreId != null &&
        supportedCentres.isNotEmpty &&
        !supportedCentres.any((c) => c.id == _selectedCentreId)) {
      _selectedCentreId = supportedCentres.first.id;
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadSlots());
    }

    final distinctDates = _slots.map((s) => s.slotDate).toSet().toList()..sort();
    final daySlots = _selectedDate == null
        ? <AppointmentSlotModel>[]
        : _slots.where((s) => s.slotDate == _selectedDate).toList();

    final upcoming = state.appointments
        .where((a) => ['booked', 'rescheduled', 'checked_in'].contains(a.status))
        .toList();
    final previous = state.appointments
        .where((a) => ['completed', 'cancelled'].contains(a.status))
        .toList();

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SectionHeader(
          title: 'Smart Appointment Booking',
          subtitle:
              'Book, reschedule, or cancel simulated appointments at illustrative Sri Lankan service centres.',
        ),
        const SizedBox(height: 14),
        const DisclaimerBanner(
          text: AppConstants.independentPlatformDisclaimer,
        ),
        const SizedBox(height: 20),

        // Booking Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Book a New Simulated Appointment',
                  style: TextStyle(fontSize: 17.5, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Requires meeting the minimum Visit Readiness threshold for the selected service. Duplicate bookings on the same date are automatically prevented.',
                  style: TextStyle(fontSize: 13, color: CivicTheme.textSecondary),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 14,
                  runSpacing: 14,
                  children: [
                    SizedBox(
                      width: 300,
                      child: DropdownButtonFormField<int>(
                        initialValue: _selectedServiceId,
                        decoration: const InputDecoration(
                          labelText: 'Select Service',
                          prefixIcon: Icon(Icons.account_balance_outlined),
                        ),
                        items: services
                            .map((s) => DropdownMenuItem(
                                  value: s.id,
                                  child: Text(s.nameFor(lang)),
                                ))
                            .toList(),
                        onChanged: (val) {
                          setState(() {
                            _selectedServiceId = val;
                            _selectedCentreId = null;
                            _selectedDate = null;
                            _selectedSlotId = null;
                            _slots = [];
                          });
                        },
                      ),
                    ),
                    SizedBox(
                      width: 360,
                      child: DropdownButtonFormField<int>(
                        initialValue: _selectedCentreId,
                        decoration: const InputDecoration(
                          labelText: 'Select Sample Service Centre',
                          prefixIcon: Icon(Icons.location_city_rounded),
                        ),
                        items: supportedCentres
                            .map((c) => DropdownMenuItem(
                                  value: c.id,
                                  child: Text(
                                    '${c.district} — ${c.name}',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ))
                            .toList(),
                        onChanged: (val) {
                          setState(() {
                            _selectedCentreId = val;
                            _selectedDate = null;
                            _selectedSlotId = null;
                          });
                          _loadSlots();
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                if (_loadingSlots)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (distinctDates.isNotEmpty) ...[
                  const Text(
                    '1. Choose Date',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: distinctDates
                        .map(
                          (d) => ChoiceChip(
                            label: Text(d),
                            selected: _selectedDate == d,
                            selectedColor: CivicTheme.softTealBg,
                            onSelected: (_) => setState(() {
                              _selectedDate = d;
                              _selectedSlotId = null;
                            }),
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    '2. Choose Available Time Slot',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: daySlots.map((slot) {
                      final selected = _selectedSlotId == slot.id;
                      return ChoiceChip(
                        label: Text(
                          '${slot.startTime}–${slot.endTime} (${slot.remainingCapacity} seats)',
                        ),
                        selected: selected,
                        selectedColor: CivicTheme.primaryBlue,
                        labelStyle: TextStyle(
                          color: !slot.isAvailable
                              ? CivicTheme.textSecondary
                              : (selected ? Colors.white : CivicTheme.textPrimary),
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                        ),
                        onSelected: slot.isAvailable
                            ? (_) => setState(() => _selectedSlotId = slot.id)
                            : null,
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _notesCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Optional Preparation Note',
                      hintText: 'E.g., Bringing original NIC and studio photo receipt',
                      prefixIcon: Icon(Icons.note_outlined),
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed:
                        (_selectedSlotId == null || _booking) ? null : _book,
                    icon: _booking
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.event_available_rounded, size: 19),
                    label: Text(_booking
                        ? 'Confirming Booking...'
                        : 'Confirm Simulated Appointment'),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 22),

        // Upcoming Appointments
        const Text(
          'Upcoming Appointments',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        if (upcoming.isEmpty)
          const EmptyStateCard(
            icon: Icons.calendar_today_rounded,
            title: 'No Upcoming Appointments',
            description:
                'Complete your readiness checklist and reserve a simulated time slot above to receive your unique reference number and automatic reminders.',
          )
        else
          for (final appt in upcoming)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 16,
                    runSpacing: 12,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 10,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                appt.serviceName,
                                style: const TextStyle(
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              StatusBadge(label: 'Ref: ${appt.referenceNumber}'),
                              StatusBadge.fromStatus(appt.status),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${appt.scheduledDate} • ${appt.scheduledStartTime} – ${appt.scheduledEndTime}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: CivicTheme.primaryBlue,
                            ),
                          ),
                          Text(
                            '${appt.centreName} (${appt.centreDistrict}) • Readiness at booking: ${appt.readinessPctAtBooking.toStringAsFixed(0)}%',
                            style: const TextStyle(
                              fontSize: 13,
                              color: CivicTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (appt.hasActiveToken)
                            FilledButton.icon(
                              onPressed: () =>
                                  state.navigateTo(NavSection.queue),
                              icon: const Icon(
                                  Icons.confirmation_number_rounded,
                                  size: 17),
                              label: const Text('Track Queue'),
                            )
                          else
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                  backgroundColor: CivicTheme.accentTeal),
                              onPressed: () => _checkIn(appt),
                              icon: const Icon(Icons.qr_code_scanner_rounded,
                                  size: 17),
                              label: const Text('Simulated Check-In'),
                            ),
                          if (appt.status != 'checked_in')
                            OutlinedButton(
                              onPressed: () => _showRescheduleDialog(appt),
                              child: const Text('Reschedule'),
                            ),
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: CivicTheme.statusDanger,
                            ),
                            onPressed: () async {
                              final messenger = ScaffoldMessenger.of(context);
                              await state.cancelAppointment(appt.id);
                              messenger.showSnackBar(
                                const SnackBar(
                                  content: Text(
                                      'Appointment cancelled and pending reminders removed.'),
                                ),
                              );
                            },
                            child: const Text('Cancel'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),

        if (previous.isNotEmpty) ...[
          const SizedBox(height: 22),
          const Text(
            'Previous & Cancelled Appointments',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          for (final appt in previous)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: ListTile(
                  title: Text('${appt.serviceName} (${appt.referenceNumber})'),
                  subtitle: Text(
                    '${appt.scheduledDate} • ${appt.scheduledStartTime} • ${appt.centreName}',
                  ),
                  trailing: StatusBadge.fromStatus(appt.status),
                ),
              ),
            ),
        ],
      ],
    );
  }
}
