import 'package:cfm_core/cfm_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../game/game_controller.dart';
import '../../game/game_scope.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../ui/bench_card.dart';
import '../../ui/kit_store_catalog.dart';
import '../../ui/formation_pitch.dart';
import '../../ui/info_pill.dart';
import '../../ui/player_marker.dart';
import '../lineup_issue_text.dart';
import 'slot_labels.dart';

/// What is being dragged: a starter (by slot) or a bench-row player (by id).
class DragPayload {
  final int? slot;
  final String? benchId;
  const DragPayload.slot(int this.slot) : benchId = null;
  const DragPayload.bench(String this.benchId) : slot = null;
}

void _reject(BuildContext context, GameController g, LineupIssue issue) {
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(content: Text(issueText(issue, g.playersById)), duration: const Duration(seconds: 2)));
}

/// Squad number: position in the squad list, 1-based.
String number(GameController g, String id) => '${g.squad.indexWhere((p) => p.id == id) + 1}';

/// Pitch with draggable players and a bench row; drops go through [GameController].
class LineupTab extends StatelessWidget {
  const LineupTab({super.key});

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    return Column(children: [
      Expanded(child: _Pitch(g)),
      _Bench(g),
    ]);
  }
}

class _Pitch extends StatelessWidget {
  final GameController g;
  const _Pitch(this.g);

  @override
  Widget build(BuildContext context) {
    final byId = g.playersById;
    final kit = g.kitFor(g.userClubId);
    return FormationPitch(
      slotSize: 62,
      formation: g.formation,
      slotBuilder: (context, slot) {
        final player = byId[g.starters[slot]]!;
        final label = slotLabel(g.formation, slot);
        final marker = PlayerMarker(
            label: label, name: player.name.split(' ').last, position: g.formation.slots[slot].position, kit: kit, number: number(g, player.id));
        return DragTarget<DragPayload>(
          onWillAcceptWithDetails: (d) => d.data.slot != slot,
          onAcceptWithDetails: (d) {
            final p = d.data;
            final issue = p.slot != null ? g.swapSlots(p.slot!, slot) : g.swapStarterWithBench(slot, p.benchId!);
            if (issue != null) _reject(context, g, issue);
          },
          builder: (context, candidates, _) => Draggable<DragPayload>(
            data: DragPayload.slot(slot),
            feedback: Transform.scale(scale: 1.15, child: SizedBox(width: 60, child: marker)),
            childWhenDragging: Opacity(opacity: 0.3, child: marker),
            child: Container(
              decoration: candidates.isEmpty
                  ? null
                  : BoxDecoration(shape: BoxShape.circle, color: T.accentGold.withValues(alpha: 0.25), border: Border.all(color: T.accentGold, width: 3)),
              alignment: Alignment.center,
              child: marker,
            ),
          ),
        );
      },
    );
  }
}

class _Bench extends StatelessWidget {
  final GameController g;
  const _Bench(this.g);

  @override
  Widget build(BuildContext context) {
    final byId = g.playersById;
    final matchday = g.matchdayBench;
    final row = g.benchRow;
    final lastMatchday = row.lastIndexWhere(matchday.contains);
    final kit = g.kitFor(g.userClubId);
    return SizedBox(
      height: 86,
      child: Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 4),
        child: Row(children: [
          Container(
            width: 26,
            height: double.infinity,
            alignment: Alignment.center,
            decoration: charcoalDecoration(),
            child: RotatedBox(quarterTurns: 3, child: Text('BENCH', style: barlow(T.fontLabel, 800, color: T.accentNeon, spacing: 1))),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: row.length,
              separatorBuilder: (_, i) => SizedBox(width: i == lastMatchday ? 20 : 8, child: i == lastMatchday ? const _Divider() : null),
              itemBuilder: (context, i) {
                final p = byId[row[i]]!;
                final card = BenchCard(
                    player: p, overall: p.attributes.overall(p.primary, g.data.balance), round: g.round, kit: kit, number: number(g, p.id));
                return DragTarget<DragPayload>(
                  onWillAcceptWithDetails: (d) => d.data.slot != null,
                  onAcceptWithDetails: (d) {
                    final issue = g.swapStarterWithBench(d.data.slot!, p.id);
                    if (issue != null) _reject(context, g, issue);
                  },
                  builder: (context, cand, _) => Draggable<DragPayload>(
                    data: DragPayload.bench(p.id),
                    maxSimultaneousDrags: p.isAvailable(g.round) ? 1 : 0,
                    // Vertical drags lift the card; horizontal drags scroll the row.
                    affinity: Axis.vertical,
                    feedback: Transform.rotate(angle: -0.05, child: card),
                    childWhenDragging: Opacity(opacity: 0.3, child: card),
                    child: BenchCard(
                        player: p,
                        overall: p.attributes.overall(p.primary, g.data.balance),
                        round: g.round,
                        kit: kit,
                        number: number(g, p.id),
                        highlight: cand.isNotEmpty),
                  ),
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) =>
      Center(child: Container(width: 3, height: 60, decoration: BoxDecoration(color: T.accentGold, borderRadius: BorderRadius.circular(1))));
}

/// Formation menu pill.
class FormationPill extends StatelessWidget {
  final GameController g;
  const FormationPill(this.g, {super.key});

  @override
  Widget build(BuildContext context) => PopupMenuButton<Formation>(
        tooltip: 'Formation',
        onSelected: g.setFormation,
        itemBuilder: (_) => [
          for (final f in Formation.presets) PopupMenuItem(value: f, child: Text(f.name, style: AppText.onDark)),
        ],
        child: InfoPill('Formation ${g.formation.name}', color: T.accentNeon, trailing: const Icon(Icons.arrow_drop_down_rounded, color: T.accentNeon)),
      );
}
