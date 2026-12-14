import 'package:material_ui/material_ui.dart';

import '../../game/game_scope.dart';
import '../../game/live_match_controller.dart';
import '../../ui/primary_button.dart';
import '../../ui/score_header.dart';
import '../../ui/stadium_background.dart';
import '../../ui/tab_pager.dart';
import '../lineup_issue_text.dart';
import '../squad/tactics_tab.dart';
import 'live_lineup_tab.dart';
import 'live_page.dart';
import 'match_controls.dart';
import 'opponent_page.dart';
import 'package:cfm_core/cfm_core.dart' show Side;

/// The live match: Opponent, Live (default), Lineup and Tactics pages. Lineup and tactics edits are
/// a draft until the user confirms them; the match only changes on Confirm.
class MatchScreen extends StatefulWidget {
  const MatchScreen({super.key});

  @override
  State<MatchScreen> createState() => _MatchScreenState();
}

class _MatchScreenState extends State<MatchScreen> {
  int page = 1;

  void _confirm(LiveMatchController c) {
    final issue = c.confirm();
    if (issue == null) return;
    final m = ScaffoldMessenger.of(context);
    m.hideCurrentSnackBar();
    m.showSnackBar(SnackBar(content: Text('${changeIssueText(issue)} Your changes were not applied.')));
  }

  void _done(LiveMatchController c) {
    final g = GameScope.of(context);
    if (c.friendly) {
      g.finishFriendly();
      Navigator.of(context).pop();
    } else {
      g.finishMatch();
      Navigator.of(context).pushReplacementNamed('/result');
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    final c = g.live;
    if (c == null) {
      return Scaffold(body: Center(child: AppButton.primary('Back', expand: false, onPressed: () => Navigator.of(context).pop())));
    }
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final dirty = c.draft.dirty;
        return PopScope(
          // Back is handled here: a league match can only be left through "See result" (which
          // applies the round), a friendly asks first when there are unconfirmed changes.
          canPop: false,
          onPopInvokedWithResult: (didPop, _) async {
            if (didPop) return;
            if (!c.friendly) {
              if (c.finished) _done(c);
              return;
            }
            if (dirty) {
              final apply = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Unconfirmed changes'),
                  content: const Text('Confirm your lineup and tactics changes, or leave without them?'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Leave')),
                    TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Confirm')),
                  ],
                ),
              );
              if (apply == null || !context.mounted) return;
              if (apply) {
                _confirm(c);
                return;
              }
            }
            _done(c);
          },
          child: Scaffold(
            body: StadiumBackground(
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Column(children: [
                    Row(children: [
                      Expanded(
                        child: ScoreHeader(
                          homeId: c.info[Side.home]!.clubId,
                          homeName: c.info[Side.home]!.name,
                          awayId: c.info[Side.away]!.clubId,
                          awayName: c.info[Side.away]!.name,
                          home: c.homeGoals,
                          away: c.awayGoals,
                        ),
                      ),
                      const SizedBox(width: 8),
                      MatchControls(c: c, editing: page >= 2, onDone: () => _done(c), onConfirm: () => _confirm(c)),
                    ]),
                    const SizedBox(height: 8),
                    Expanded(
                      child: TabPager(
                        labels: const ['Opponent', 'Live', 'Lineup', 'Tactics'],
                        initialPage: 1,
                        marked: dirty ? const {2, 3} : const {},
                        pagePadding: const EdgeInsets.fromLTRB(0, 4, 0, 0),
                        onChanged: (i) => setState(() => page = i),
                        pages: [
                          OpponentPage(c, g.data.balance),
                          LivePage(c),
                          LiveLineupTab(c, g.data.balance, g.round),
                          TacticsTab(value: c.draft.tactics, onChanged: c.draft.setTactics),
                        ],
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
