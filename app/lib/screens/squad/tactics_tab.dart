import 'dart:async';

import 'package:cfm_core/cfm_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../game/game_scope.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../ui/app_card.dart';
import '../../ui/tag_chip.dart';
import '../../ui/segmented_choice.dart';

/// Attack (mentality, tempo, width) and Defense (pressing, line). Without arguments it edits the
/// squad's tactics and every change applies at once; with [value] and [onChanged] it edits that value
/// (the live match uses it for its unconfirmed draft).
class TacticsTab extends StatefulWidget {
  final Tactics? value;
  final ValueChanged<Tactics>? onChanged;
  const TacticsTab({super.key, this.value, this.onChanged});

  @override
  State<TacticsTab> createState() => _TacticsTabState();
}

class _TacticsTabState extends State<TacticsTab> {
  bool saved = false;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _change(void Function() apply) {
    apply();
    _timer?.cancel();
    setState(() => saved = true);
    _timer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => saved = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    final t = widget.value ?? g.tactics;
    void set(Tactics n) => widget.onChanged != null ? widget.onChanged!(n) : g.setTactics(n);
    Tactics with_({Mentality? m, Level? pr, Level? ln, Level? tp, Level? w}) => Tactics(
        mentality: m ?? t.mentality, pressing: pr ?? t.pressing, line: ln ?? t.line, tempo: tp ?? t.tempo, width: w ?? t.width);

    Widget row(String name, List<String> opts, int sel, ValueChanged<int> on, {double font = T.fontLabel}) => Container(
          height: 50,
          margin: const EdgeInsets.only(top: 3),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: rowDecoration(),
          child: Row(children: [
            SizedBox(width: 84, child: Text(name, style: AppText.rowStrong, maxLines: 2)),
            Expanded(child: SegmentedChoice(options: opts, selected: sel, onChanged: (i) => _change(() => on(i)), fontSize: font)),
          ]),
        );
    final savedTag = saved && widget.onChanged == null
        ? Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.check_rounded, size: 18, color: T.inkOnDark),
            Text('SAVED', style: barlow(T.fontLabel, 800, color: T.inkOnDark)),
          ])
        : null;

    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
        child: Panel(
          title: 'Attack',
          trailing: savedTag,
          child: Column(children: [
            row('Mentality', const ['Ultra def', 'Defensive', 'Balanced', 'Attacking', 'Ultra att'], t.mentality.index,
                (i) => set(with_(m: Mentality.values[i])), font: 12),
            row('Tempo', const ['Low', 'Medium', 'High'], t.tempo.index, (i) => set(with_(tp: Level.values[i]))),
            row('Width', const ['Narrow', 'Normal', 'Wide'], t.width.index, (i) => set(with_(w: Level.values[i]))),
          ]),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Panel(
          title: 'Defence',
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            row('Pressing', const ['Low', 'Medium', 'High'], t.pressing.index, (i) => set(with_(pr: Level.values[i]))),
            row('Defensive line', const ['Deep', 'Normal', 'High'], t.line.index, (i) => set(with_(ln: Level.values[i]))),
            Container(
              margin: const EdgeInsets.only(top: 3),
              padding: const EdgeInsets.all(10),
              decoration: rowDecoration(),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const TagChip('i'),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                      'Higher pressing wins the ball more but tires players and risks cards. A high line squeezes space but leaves gaps behind.',
                      style: AppText.rowMuted),
                ),
              ]),
            ),
          ]),
        ),
      ),
    ]);
  }
}
