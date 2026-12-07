import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// Row of bevelled options; the selected one is charcoal with neon text.
class SegmentedChoice extends StatelessWidget {
  final List<String> options;
  final int selected;
  final ValueChanged<int> onChanged;
  final double fontSize;

  const SegmentedChoice({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.fontSize = T.fontLabel,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 36,
        child: Row(children: [
          for (var i = 0; i < options.length; i++)
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(left: i == 0 ? 0 : 3),
                child: Semantics(
                  button: true,
                  selected: i == selected,
                  label: options[i],
                  child: GestureDetector(
                    onTap: () => onChanged(i),
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      alignment: Alignment.center,
                      decoration: i == selected
                          ? charcoalDecoration(radius: T.radiusSm, raised: true)
                          : BoxDecoration(
                              gradient: const LinearGradient(
                                  begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [T.panelRowTop, T.panelRowBottom]),
                              borderRadius: BorderRadius.circular(T.radiusSm),
                              border: Border.all(color: T.panelRowEdge),
                            ),
                      child: Text(options[i].toUpperCase(),
                          maxLines: 1,
                          style: barlow(fontSize, 700, color: i == selected ? T.accentNeon : T.inkMuted, spacing: 0.3)),
                    ),
                  ),
                ),
              ),
            ),
        ]),
      );
}
