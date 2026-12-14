import 'package:cfm_core/cfm_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../game/live_match_controller.dart';
import '../../game/match_draft.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../ui/bench_card.dart';
import '../../ui/formation_pitch.dart';
import '../../ui/player_marker.dart';
import '../../ui/shake.dart';
import '../../ui/swap_markers.dart';
import '../lineup_issue_text.dart';
import '../squad/slot_labels.dart';

/// What is being dragged: where it comes from and which player it is.
class _Drag {
  final DraftEntry from;
  final String id;
  const _Drag(this.from, this.id);
}

/// Page 3: the user's side of the live match. Drops rearrange the unconfirmed draft only (see
/// [LiveMatchController.draft]); the match changes when the user presses Confirm. A player the draft
/// takes off sits on the bench with a red arrow and can be put back; the one who replaces him has a
/// green arrow; both glow. After Confirm the arrows stay, and the players who went off are dimmed
/// and can no longer be dragged.
class LiveLineupTab extends StatefulWidget {
  final LiveMatchController c;
  final Balance balance;
  final int round;
  const LiveLineupTab(this.c, this.balance, this.round, {super.key});

  @override
  State<LiveLineupTab> createState() => _LiveLineupTabState();
}

class _LiveLineupTabState extends State<LiveLineupTab> {
  String? shaking;
  int shakeTick = 0;

  void drop(String source, ChangeIssue? issue) {
    if (issue == null) return;
    setState(() {
      shaking = source;
      shakeTick++;
    });
    final m = ScaffoldMessenger.of(context);
    m.hideCurrentSnackBar();
    m.showSnackBar(SnackBar(content: Text(changeIssueText(issue)), duration: const Duration(seconds: 2)));
  }

  int tickFor(String id) => id == shaking ? shakeTick : 0;

  @override
  Widget build(BuildContext context) {
    final c = widget.c, draft = c.draft;
    final kit = c.info[c.userSide]!.kit;
    final formation = draft.live.formation;
    final sheet = c.userSide == Side.home ? c.live.session.input.home : c.live.session.input.away;
    final numbers = {for (final (i, id) in sheet.players.keys.indexed) id: '${i + 1}'};
    final slots = draft.slots;
    final changed = draft.changed, on = {...draft.incoming, ...draft.subbedOn}, outgoing = draft.outgoing;

    final pitch = FormationPitch(
      slotSize: 62,
      formation: formation,
      slotBuilder: (context, slot) {
        final id = slots[slot];
        if (id == null) return const Center(child: Icon(Icons.block_rounded, color: T.inkOnDarkMuted, size: 26)); // sent off
        final p = draft.player(id)!;
        final plain = PlayerMarker(
            label: slotLabel(formation, slot),
            name: p.name.split(' ').last,
            position: formation.slots[slot].position,
            kit: kit,
            number: numbers[id]);
        final marker = Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
          plain,
          if (on.contains(id)) const Positioned(top: -2, left: 4, child: SwapBadge.on()),
        ]);
        final shown = changed.contains(id) ? SwapGlow(child: marker) : marker;
        return DragTarget<_Drag>(
          onWillAcceptWithDetails: (d) => d.data.id != id,
          onAcceptWithDetails: (d) => drop(d.data.id, draft.swap(d.data.from, DraftSlot(slot))),
          builder: (context, cand, _) => Shake(
            tick: tickFor(id),
            child: Draggable<_Drag>(
              data: _Drag(DraftSlot(slot), id),
              feedback: Transform.scale(scale: 1.15, child: SizedBox(width: 60, child: plain)),
              childWhenDragging: Opacity(opacity: 0.3, child: marker),
              child: Container(
                decoration: cand.isEmpty
                    ? null
                    : BoxDecoration(shape: BoxShape.circle, color: T.accentGold.withValues(alpha: 0.25), border: Border.all(color: T.accentGold, width: 3)),
                alignment: Alignment.center,
                child: shown,
              ),
            ),
          ),
        );
      },
    );

    Widget card(Player p, {bool highlight = false, bool down = false}) => Stack(clipBehavior: Clip.none, children: [
          BenchCard(
              player: p,
              overall: p.attributes.overall(p.primary, widget.balance),
              round: widget.round,
              kit: kit,
              number: numbers[p.id],
              highlight: highlight),
          if (down) const Positioned(top: -4, right: -4, child: SwapBadge.off()),
        ]);

    final row = draft.row;
    return Column(children: [
      Expanded(
        child: Stack(children: [
          Positioned.fill(child: pitch),
          Positioned(
            top: 6,
            right: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: charcoalDecoration(radius: T.radiusSm),
              child: Text('Subs left ${draft.subsLeft}', style: barlow(T.fontLabel, 800, color: T.accentNeon)),
            ),
          ),
        ]),
      ),
      SizedBox(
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
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final id = row[i];
                  if (draft.isFrozen(id)) {
                    // Went off in a confirmed change (or injured): visible, dimmed, out of play.
                    return Opacity(opacity: 0.45, child: card(draft.player(id)!, down: true));
                  }
                  final p = draft.player(id)!;
                  final out = outgoing.contains(id);
                  return DragTarget<_Drag>(
                    onWillAcceptWithDetails: (d) => d.data.from is DraftSlot,
                    onAcceptWithDetails: (d) => drop(d.data.id, draft.swap(d.data.from, DraftBench(id))),
                    builder: (context, cand, _) => Shake(
                      tick: tickFor(id),
                      child: Draggable<_Drag>(
                        data: _Drag(DraftBench(id), id),
                        // Vertical drags lift the card; horizontal drags scroll the row.
                        affinity: Axis.vertical,
                        feedback: Transform.rotate(angle: -0.05, child: card(p)),
                        childWhenDragging: Opacity(opacity: 0.3, child: card(p)),
                        child: card(p, highlight: out || cand.isNotEmpty, down: out),
                      ),
                    ),
                  );
                },
              ),
            ),
          ]),
        ),
      ),
    ]);
  }
}
