import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:offline_liturgy/classes/office_elements_class.dart';
import 'package:offline_liturgy/classes/hymns_class.dart';
import 'package:aelf_flutter/widgets/reading_list_view.dart';
import 'package:aelf_flutter/states/currentZoomState.dart';
import 'package:aelf_flutter/widgets/liturgy_part_title.dart';
import 'package:aelf_flutter/widgets/liturgy_row.dart';
import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/office_common_widgets.dart';

/// Hymn selector using pre-hydrated HymnEntry data.
/// No YAML loading needed — hymnData is already resolved.
///
/// Controlled, like ReadingChoiceSelector (office_common_widgets.dart):
/// [selectedIndex] and [onSelected] are owned by the caller, so the choice
/// lives in the office's own State (e.g. _MorningOfficeDisplayState's
/// _selectedHymnIndex) rather than being stranded here — reachable from the
/// PDF export the same way the invitatory psalm choice already is.
class HymnSelectorWithTitle extends StatelessWidget {
  final String title;
  final List<HymnEntry> hymns;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final bool shrinkWrap;
  final Widget? footer;

  const HymnSelectorWithTitle({
    super.key,
    required this.title,
    required this.hymns,
    required this.selectedIndex,
    required this.onSelected,
    this.shrinkWrap = false,
    this.footer,
  });

  Hymns? _selectedHymn(int clampedIndex) => hymns[clampedIndex].hymnData;

  @override
  Widget build(BuildContext context) {
    if (hymns.isEmpty) {
      return const Center(child: Text('Aucune hymne disponible'));
    }

    // Defensive, like ReadingChoiceSelector's own clamp: the hymn list can
    // shrink (a new day's office) without this index being reset.
    final clampedIndex = selectedIndex.clamp(0, hymns.length - 1);
    final selectedHymn = _selectedHymn(clampedIndex);

    final zoom = context.watch<CurrentZoom>().value;
    final bodyStyle = Theme.of(context).textTheme.bodyMedium;
    final errorColor = Theme.of(context).colorScheme.secondary;
    final hymnTitleStyle = Theme.of(context).textTheme.titleMedium?.copyWith(
          fontSize: 16 * zoom / 100,
          fontWeight: FontWeight.bold,
        );

    return ReadingListView(
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: tabScrollPadding(zoom,
          shrinkWrap: shrinkWrap,
          base: EdgeInsets.only(bottom: 16.0 * zoom / 100)),
      children: [
        LiturgyPartTitle(title, left: LiturgyRowLeft.indent),
        LiturgyRow(
          builder: (context, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (hymns.length > 1)
                DropdownButton<int>(
                  value: clampedIndex,
                  style: hymnTitleStyle,
                  hint: Text('Sélectionner une hymne', style: bodyStyle),
                  isExpanded: true,
                  isDense: true,
                  underline: const SizedBox(),
                  selectedItemBuilder: (context) => List.generate(
                    hymns.length,
                    (index) => Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        hymns[index].hymnData?.title ?? hymns[index].code,
                        style: hymnTitleStyle,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  items: List.generate(hymns.length, (index) {
                    final hymn = hymns[index].hymnData;
                    final code = hymns[index].code;
                    return DropdownMenuItem<int>(
                      value: index,
                      child: Text(
                        hymn?.title ?? 'Hymne introuvable: $code',
                        style: hymnTitleStyle?.copyWith(
                          fontSize: 10 * zoom / 100,
                        ),
                      ),
                    );
                  }),
                  onChanged: (int? newIndex) {
                    if (newIndex != null) onSelected(newIndex);
                  },
                ),
              if (selectedHymn != null) ...[
                if (hymns.length == 1)
                  Text(selectedHymn.title, style: hymnTitleStyle),
                if (selectedHymn.author != null &&
                    selectedHymn.author!.isNotEmpty) ...[
                  SizedBox(height: 2 * zoom / 100),
                  Opacity(
                    opacity: 0.7,
                    child: Text(
                      selectedHymn.author!,
                      style: bodyStyle?.copyWith(
                        fontSize: 10 * zoom / 100,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                ] else
                  SizedBox(height: 8 * zoom / 100),
              ] else
                Text(
                  'Hymne introuvable: ${hymns[clampedIndex].code}',
                  style: bodyStyle?.copyWith(color: errorColor),
                ),
            ],
          ),
        ),
        if (selectedHymn != null) ...[
          SizedBox(height: 16 * zoom / 100),
          LiturgyRow(
            left: LiturgyRowLeft.none,
            builder: (context, _) =>
                HymnContentDisplay(content: selectedHymn.content),
          ),
        ],
        if (footer != null && !shrinkWrap) footer!,
      ],
    );
  }
}
