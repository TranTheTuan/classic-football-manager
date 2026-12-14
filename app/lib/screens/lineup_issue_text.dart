import 'package:cfm_core/cfm_core.dart';

/// Plain-words reason for a lineup problem.
String issueText(LineupIssue i, Map<String, Player> players) {
  final who = i.playerId == null ? '' : (players[i.playerId]?.name ?? 'A player');
  return switch (i.kind) {
    LineupIssueKind.wrongCount => 'The starting XI needs 11 players.',
    LineupIssueKind.duplicate => '$who is picked twice.',
    LineupIssueKind.unknownPlayer => 'Unknown player in the lineup.',
    LineupIssueKind.injured => '$who is injured.',
    LineupIssueKind.suspended => '$who is suspended.',
    LineupIssueKind.noGoalkeeper => 'A goalkeeper must play in goal.',
    LineupIssueKind.benchTooLarge => 'The bench can hold 7 players.',
  };
}

/// Plain-words reason a live change was refused.
String changeIssueText(ChangeIssue i) => switch (i) {
      ChangeIssue.finished => 'The match is over.',
      ChangeIssue.unknownOut => 'That player is no longer on the pitch.',
      ChangeIssue.unknownIn => 'That player is not on the bench.',
      ChangeIssue.subLimit => 'No substitutions left.',
      ChangeIssue.sentOff => 'A sent-off player cannot be moved.',
      ChangeIssue.sameSlot => 'Pick two different players.',
      ChangeIssue.goalkeeperSwap => 'The goalkeeper cannot swap positions.',
    };
