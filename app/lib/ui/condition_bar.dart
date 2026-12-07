import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';

/// Fitness bar in a recessed track: green from 75, yellow from 50, orange below.
class ConditionBar extends StatelessWidget {
  final int value;
  final double width;
  const ConditionBar(this.value, {super.key, this.width = 56});

  @override
  Widget build(BuildContext context) {
    final v = value.clamp(0, 100);
    final color = v >= 75 ? T.conditionHigh : (v >= 50 ? T.conditionMid : T.conditionLow);
    return Semantics(
      label: 'Fitness $v percent',
      child: Container(
        width: width,
        height: 10,
        decoration: BoxDecoration(
          color: T.inkOnDark,
          borderRadius: BorderRadius.circular(T.radiusSm),
          border: Border.all(color: T.panelRowEdge),
        ),
        clipBehavior: Clip.antiAlias,
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: v / 100,
          heightFactor: 1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                  begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(color, T.inkOnDark, 0.35)!, color]),
            ),
          ),
        ),
      ),
    );
  }
}
