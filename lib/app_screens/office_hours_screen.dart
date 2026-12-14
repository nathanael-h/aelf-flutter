import 'package:aelf_flutter/states/officeScheduleState.dart';
import 'package:aelf_flutter/utils/office_schedule.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Lets the reader set when the app moves from one office to the next.
class OfficeHoursScreen extends StatelessWidget {
  const OfficeHoursScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<OfficeScheduleState>();
    final schedule = state.schedule;

    return Scaffold(
      appBar: AppBar(title: const Text('Heures des offices')),
      body: ListView(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
            child:
                Text('L’application s’ouvre sur l’office du moment. Choisissez '
                    'l’heure à partir de laquelle chacun est proposé. Avant '
                    'l’heure des lectures, elle reste sur les complies de la '
                    'veille.'),
          ),
          for (final slot in OfficeSlot.values)
            ListTile(
              title: Text(slot.label),
              subtitle: slot == OfficeSlot.sundayMass
                  ? const Text('Proposée jusqu’à l’heure de sexte')
                  : null,
              trailing: Text(
                formatOfficeTime(schedule.startOf(slot)),
                style: TextStyle(
                  color: Theme.of(context).colorScheme.secondary,
                  fontSize: 16,
                ),
              ),
              onTap: () => _pickTime(context, slot),
            ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.secondary,
              ),
              icon: const Icon(Icons.restore),
              label: const Text('Rétablir les heures par défaut'),
              onPressed: schedule.isStandard ? null : state.reset,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickTime(BuildContext context, OfficeSlot slot) async {
    final state = context.read<OfficeScheduleState>();
    final messenger = ScaffoldMessenger.of(context);
    final start = state.schedule.startOf(slot);

    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: start ~/ 60, minute: start % 60),
      helpText: slot.label,
      builder: (context, child) {
        final theme = Theme.of(context);
        // The dark theme's primary color is a background tone, unreadable on
        // the dial: use the accent color in both themes.
        return Localizations.override(
          context: context,
          locale: const Locale('fr', 'FR'),
          child: Theme(
            data: theme.copyWith(
              colorScheme: theme.colorScheme.copyWith(
                primary: theme.colorScheme.secondary,
                onPrimary: theme.brightness == Brightness.dark
                    ? Colors.black
                    : Colors.white,
              ),
            ),
            child: MediaQuery(
              data:
                  MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
              child: child!,
            ),
          ),
        );
      },
    );
    if (picked == null) return;

    final accepted =
        await state.setStart(slot, picked.hour * 60 + picked.minute);
    if (accepted) return;
    messenger.showSnackBar(
      SnackBar(content: Text(_orderMessage(state.schedule, slot))),
    );
  }

  /// Why a time was refused for [slot].
  static String _orderMessage(OfficeSchedule schedule, OfficeSlot slot) {
    final (:after, :before) = schedule.boundsOf(slot);
    String time(OfficeSlot other) =>
        '${other.label} (${formatOfficeTime(schedule.startOf(other))})';
    final conditions = [
      if (after != null) 'après ${time(after)}',
      if (before != null) 'avant ${time(before)}',
    ].join(' et ');
    return '${slot.label} : choisissez une heure $conditions.';
  }
}
