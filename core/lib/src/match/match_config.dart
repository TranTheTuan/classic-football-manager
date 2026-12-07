import '../model/balance.dart';

/// Match constants read once per simulation from [Balance].
class MatchConfig {
  final int homeAdvDeci, possK, possMin, possMax;
  final int chanceBase, chanceK, chanceMin, chanceMax;
  final int otBase, otK, otMin, otMax, goalBase, goalK, goalMin, goalMax;
  final int bigChanceXg, yellowPpm, redPpm, injuryPpm, injuryMaxRounds, redBanMax;
  final int fatigueBase, fatigueStaminaK, fatigueMin, maxSubs, stoppageMax;
  final List<int> mentalityAtt, mentalityDef, pressMid, pressYellow, pressFatigue;
  final List<int> tempoChance, tempoFatigue, lineMid, lineDef, widthAtt, widthDef;

  MatchConfig(Balance b)
      : homeAdvDeci = b.integer('match.homeAdvDeci'),
        possK = b.integer('match.possK'),
        possMin = b.integer('match.possMin'),
        possMax = b.integer('match.possMax'),
        chanceBase = b.integer('match.chanceBase'),
        chanceK = b.integer('match.chanceK'),
        chanceMin = b.integer('match.chanceMin'),
        chanceMax = b.integer('match.chanceMax'),
        otBase = b.integer('match.otBase'),
        otK = b.integer('match.otK'),
        otMin = b.integer('match.otMin'),
        otMax = b.integer('match.otMax'),
        goalBase = b.integer('match.goalBase'),
        goalK = b.integer('match.goalK'),
        goalMin = b.integer('match.goalMin'),
        goalMax = b.integer('match.goalMax'),
        bigChanceXg = b.integer('match.bigChanceXg'),
        yellowPpm = b.integer('match.yellowPpm'),
        redPpm = b.integer('match.redPpm'),
        injuryPpm = b.integer('match.injuryPpm'),
        injuryMaxRounds = b.integer('match.injuryMaxRounds'),
        redBanMax = b.integer('match.redBanMax'),
        fatigueBase = b.integer('match.fatigueBase'),
        fatigueStaminaK = b.integer('match.fatigueStaminaK'),
        fatigueMin = b.integer('match.fatigueMin'),
        maxSubs = b.integer('match.maxSubs'),
        stoppageMax = b.integer('match.stoppageMax'),
        mentalityAtt = b.ints('match.mentalityAtt'),
        mentalityDef = b.ints('match.mentalityDef'),
        pressMid = b.ints('match.pressMid'),
        pressYellow = b.ints('match.pressYellow'),
        pressFatigue = b.ints('match.pressFatigue'),
        tempoChance = b.ints('match.tempoChance'),
        tempoFatigue = b.ints('match.tempoFatigue'),
        lineMid = b.ints('match.lineMid'),
        lineDef = b.ints('match.lineDef'),
        widthAtt = b.ints('match.widthAtt'),
        widthDef = b.ints('match.widthDef');
}
