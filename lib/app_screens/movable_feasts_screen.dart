import 'package:aelf_flutter/states/liturgyState.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/choice_selectors.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Lets the reader choose the day of the feasts whose date depends on the place,
/// overriding the one of the selected location.
class MovableFeastsScreen extends StatelessWidget {
  const MovableFeastsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LiturgyState>();

    return Scaffold(
      appBar: AppBar(title: const Text('Fêtes changeantes')),
      body: ListView(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text('Modification manuelle de la date des fêtes '
                'changeantes, à la place de celle du lieu choisi.'),
          ),
          _buildChoice(
            context,
            title: "Date de l'Épiphanie",
            segments: const {'day': '6 janvier', 'sunday': 'Dimanche'},
            selected: state.epiphanyDateOverride ?? state.locationEpiphanyDate,
            onSelected: state.updateEpiphanyDate,
          ),
          _buildChoice(
            context,
            title: "Date de l'Ascension",
            segments: const {'thursday': 'Jeudi', 'sunday': 'Dimanche'},
            selected:
                state.ascensionDateOverride ?? state.locationAscensionDate,
            onSelected: state.updateAscensionDate,
          ),
          _buildChoice(
            context,
            title: 'Date du Corpus Domini',
            segments: const {'thursday': 'Jeudi', 'sunday': 'Dimanche'},
            selected: state.corpusDominiDateOverride ??
                state.locationCorpusDominiDate,
            onSelected: state.updateCorpusDominiDate,
          ),
        ],
      ),
    );
  }

  /// One feast, with its possible days ([segments], values to labels).
  Widget _buildChoice(
    BuildContext context, {
    required String title,
    required Map<String, String> segments,
    required String selected,
    required ValueChanged<String> onSelected,
  }) {
    final values = segments.keys.toList();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          SegmentedChoice(
            labels: segments.values.toList(),
            selectedIndex: values.indexOf(selected),
            onSelected: (i) => onSelected(values[i]),
          ),
        ],
      ),
    );
  }
}
