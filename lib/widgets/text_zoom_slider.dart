import 'package:aelf_flutter/states/currentZoomState.dart';
import 'package:flutter/material.dart';

class TextZoomSlider extends StatelessWidget {
  const TextZoomSlider({super.key, required this.zoom});

  final CurrentZoom zoom;
  static const double _step = 5;

  @override
  Widget build(BuildContext context) {
    final value = zoom.value;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Réduire la taille du texte',
            onPressed: value > CurrentZoom.minZoom
                ? () => zoom.updateZoom(zoom.value - _step)
                : null,
            icon: const Icon(Icons.remove),
          ),
          Expanded(
            child: Slider(
              min: CurrentZoom.minZoom,
              max: CurrentZoom.maxZoom,
              divisions:
                  ((CurrentZoom.maxZoom - CurrentZoom.minZoom) / _step).round(),
              value: value,
              onChanged: (v) => zoom.updateZoom(v, persist: false),
              onChangeEnd: (_) => zoom.persist(),
            ),
          ),
          IconButton(
            tooltip: 'Augmenter la taille du texte',
            onPressed: value < CurrentZoom.maxZoom
                ? () => zoom.updateZoom(zoom.value + _step)
                : null,
            icon: const Icon(Icons.add),
          ),
        ],
      ),
    );
  }
}
