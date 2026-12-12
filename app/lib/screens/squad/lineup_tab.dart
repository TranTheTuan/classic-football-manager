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
import '../../ui/shake.dart';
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

/// Width of the lifted marker while dragging (scaled 1.15x on screen).
const _feedbackWidth = 60.0;

/// Squad number: position in the squad list, 1-based.
String number(GameController g, String id) => '${g.squad.indexWhere((p) => p.id == id) + 1}';

/// Pitch with draggable players and a bench row; drops go through [GameController].
/// Swaps glide, arrivals fade in and refused drops shake (see [_LineupTabState]).
class LineupTab extends StatefulWidget {
  const LineupTab({super.key});

  @override
  State<LineupTab> createState() => _LineupTabState();
}

class _LineupTabState extends State<LineupTab> {
  /// Global centres where pitch players start the frame after a drop (the drop point, or the bench
  /// card a player comes from); the next frame they glide from there to their slots.
  Map<String, Offset> glideFrom = const {};
  /// The player that moved onto a bench card in the last drop: fades in there.
  String? entering;
  /// Players that just swapped: a gold ring confirms when they land.
  Set<String> landed = const {};
  int landTick = 0;
  /// The source of the last refused drop, and a counter so the same source can shake again.
  String? shaking;
  int shakeTick = 0;

  /// Applies a drop: [swap] runs the controller change and returns its issue, if any.
  void drop({
    required LineupIssue? Function() swap,
    required String source,
    required Set<String> swapped,
    Map<String, Offset> from = const {},
    String? toBench,
  }) {
    final issue = swap();
    setState(() {
      if (issue == null) {
        glideFrom = from;
        entering = toBench;
        landed = swapped;
        landTick++;
      } else {
        shaking = source;
        shakeTick++;
      }
    });
    if (issue != null) {
      _reject(context, GameScope.of(context), issue);
      return;
    }
    // One frame at the start points, then let go: the players glide to their slots.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => glideFrom = const {});
    });
  }

  int tickFor(String id) => id == shaking ? shakeTick : 0;
  int landFor(String id) => landed.contains(id) ? landTick : 0;

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    return Column(children: [
      Expanded(child: _Pitch(g, this)),
      _Bench(g, this),
    ]);
  }
}

class _Pitch extends StatelessWidget {
  final GameController g;
  final _LineupTabState s;
  const _Pitch(this.g, this.s);

  @override
  Widget build(BuildContext context) {
    final byId = g.playersById;
    final kit = g.kitFor(g.userClubId);
    return FormationPitch(
      slotSize: 62,
      formation: g.formation,
      keyOf: (slot) => g.starters[slot],
      startAt: (id) => s.glideFrom[id],
      slotBuilder: (context, slot) {
        final player = byId[g.starters[slot]]!;
        final label = slotLabel(g.formation, slot);
        final marker = PlayerMarker(
            label: label, name: player.name.split(' ').last, position: g.formation.slots[slot].position, kit: kit, number: number(g, player.id));
        return DragTarget<DragPayload>(
          onWillAcceptWithDetails: (d) => d.data.slot != slot,
          onAcceptWithDetails: (d) {
            final p = d.data;
            // centre of the dragged copy where the finger let go
            final dropped = d.offset + const Offset(_feedbackWidth / 2, _feedbackWidth / 2);
            if (p.slot != null) {
              final carried = g.starters[p.slot!];
              s.drop(
                  swap: () => g.swapSlots(p.slot!, slot),
                  source: carried,
                  swapped: {carried, player.id},
                  from: {carried: dropped});
            } else {
              final benchId = p.benchId!;
              // the bench player glides in from the drop point; the starter appears on the bench card
              s.drop(
                  swap: () => g.swapStarterWithBench(slot, benchId),
                  source: benchId,
                  swapped: {benchId},
                  from: {benchId: dropped},
                  toBench: player.id);
            }
          },
          // Shake sits outside the Draggable: the Draggable rebuilds its child fresh after a drop.
          builder: (context, candidates, _) => LandingPulse(
            tick: s.landFor(player.id),
            child: Shake(
            tick: s.tickFor(player.id),
            child: Draggable<DragPayload>(
            data: DragPayload.slot(slot),
            feedback: Transform.scale(scale: 1.15, child: SizedBox(width: _feedbackWidth, child: marker)),
            childWhenDragging: Opacity(opacity: 0.3, child: marker),
            child: Container(
              decoration: candidates.isEmpty
                  ? null
                  : BoxDecoration(shape: BoxShape.circle, color: T.accentGold.withValues(alpha: 0.25), border: Border.all(color: T.accentGold, width: 3)),
              alignment: Alignment.center,
              child: marker,
            ),
          ))),
        );
      },
    );
  }
}

class _Bench extends StatelessWidget {
  final GameController g;
  final _LineupTabState s;
  const _Bench(this.g, this.s);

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
                    final slot = d.data.slot!;
                    final starter = g.starters[slot];
                    // the starter appears on this card; the bench player glides from the card to the slot
                    final box = context.findRenderObject() as RenderBox;
                    s.drop(
                        swap: () => g.swapStarterWithBench(slot, p.id),
                        source: starter,
                        swapped: {p.id},
                        from: {p.id: box.localToGlobal(box.size.center(Offset.zero))},
                        toBench: starter);
                  },
                  builder: (context, cand, _) => Shake(
                    tick: s.tickFor(p.id),
                    child: Draggable<DragPayload>(
                    data: DragPayload.bench(p.id),
                    maxSimultaneousDrags: p.isAvailable(g.round) ? 1 : 0,
                    // Vertical drags lift the card; horizontal drags scroll the row.
                    affinity: Axis.vertical,
                    feedback: Transform.rotate(angle: -0.05, child: card),
                    childWhenDragging: Opacity(opacity: 0.3, child: card),
                    child: Entrance(
                      key: ValueKey(p.id),
                      play: p.id == s.entering,
                      child: BenchCard(
                          player: p,
                          overall: p.attributes.overall(p.primary, g.data.balance),
                          round: g.round,
                          kit: kit,
                          number: number(g, p.id),
                          highlight: cand.isNotEmpty),
                    ),
                  )),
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
