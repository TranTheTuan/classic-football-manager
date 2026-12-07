import 'dart:convert';
import 'dart:io';

import 'package:cfm_core/cfm_core.dart';

Map<String, dynamic> _load(String f) =>
    jsonDecode(File.fromUri(Platform.script.resolve('../../data/$f')).readAsStringSync());

void main(List<String> args) {
  var seed = 1, seasons = 1, verbose = false;
  for (var i = 0; i < args.length; i++) {
    switch (args[i]) {
      case '--seed':
        seed = int.parse(args[++i]);
      case '--seasons':
        seasons = int.parse(args[++i]);
      case '--verbose':
        verbose = true;
      default:
        stderr.writeln('usage: sim.dart [--seed N] [--seasons N] [--verbose]');
        exit(64);
    }
  }
  final b = Balance.fromJson(_load('balance.json'));
  final world = generateWorld(seed, b, NamePools.fromJson(_load('names.json')));
  final nameOf = {for (final c in world.clubs) c.id: c.name};

  var state = SeasonState.start(world.clubs, seed);
  var matches = 0, goals = 0, yellows = 0, reds = 0, injuries = 0;
  for (var s = 1; s <= seasons; s++) {
    while (!state.isOver) {
      final (next, played) = playRound(state, seed * 1000 + s, b);
      for (final pm in played) {
        matches++;
        goals += pm.result.homeGoals + pm.result.awayGoals;
        for (final e in pm.result.events) {
          if (e.type == EventType.yellow) yellows++;
          if (e.type == EventType.red) reds++;
          if (e.type == EventType.injury) injuries++;
        }
      }
      if (verbose && s == 1 && state.round == 0) {
        final pm = played.first;
        print('${nameOf[pm.fixture.homeId]} ${pm.result.homeGoals}-${pm.result.awayGoals} ${nameOf[pm.fixture.awayId]}');
        pm.result.events.forEach(print);
      }
      state = next;
    }
    final t = state.table;
    print('Season $s champion: ${nameOf[t.first.clubId]} (${t.first.points} pts)');
    if (s == seasons) {
      print('\n  #  Club                     P   W   D   L   GF  GA  GD  Pts');
      for (var i = 0; i < t.length; i++) {
        final r = t[i];
        print('${(i + 1).toString().padLeft(3)}  ${nameOf[r.clubId]!.padRight(22)} ${r.played.toString().padLeft(3)}'
            '${r.won.toString().padLeft(4)}${r.drawn.toString().padLeft(4)}${r.lost.toString().padLeft(4)}'
            '${r.gf.toString().padLeft(5)}${r.ga.toString().padLeft(4)}${r.gd.toString().padLeft(4)}${r.points.toString().padLeft(5)}');
      }
    } else {
      state = state.nextSeason(seed + s);
    }
  }
  print('\nmatches=$matches goals/match=${(goals / matches).toStringAsFixed(2)} '
      'yellow/match=${(yellows / matches).toStringAsFixed(2)} red/match=${(reds / matches).toStringAsFixed(3)} '
      'injuries/match=${(injuries / matches).toStringAsFixed(3)}');
}
