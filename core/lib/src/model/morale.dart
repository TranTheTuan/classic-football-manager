import 'balance.dart';

/// Morale as the player sees it; stored as a 0-100 int on [Player.morale].
enum MoraleTier { bad, average, high }

MoraleTier moraleTier(int morale, Balance b) {
  if (morale < b.integer('care.moraleBadBelow')) return MoraleTier.bad;
  if (morale >= b.integer('care.moraleHighFrom')) return MoraleTier.high;
  return MoraleTier.average;
}

int moraleValue(MoraleTier t, Balance b) => b.integer('care.morale${switch (t) {
      MoraleTier.bad => 'Bad',
      MoraleTier.average => 'Average',
      MoraleTier.high => 'High',
    }}');

/// Morale value one tier below [morale] (Bad stays Bad).
int moraleDown(int morale, Balance b) {
  final t = moraleTier(morale, b);
  return moraleValue(t == MoraleTier.high ? MoraleTier.average : MoraleTier.bad, b);
}
