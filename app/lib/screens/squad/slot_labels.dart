import 'package:cfm_core/cfm_core.dart';

/// Detailed slot labels per preset formation (the core only knows GK/DEF/MID/FWD).
/// Order matches `Formation.slots`.
const _labels = {
  '4-4-2': ['GK', 'LB', 'CB', 'CB', 'RB', 'LM', 'CM', 'CM', 'RM', 'ST', 'ST'],
  '4-3-3': ['GK', 'LB', 'CB', 'CB', 'RB', 'CM', 'CM', 'CM', 'LW', 'ST', 'RW'],
  '3-5-2': ['GK', 'CB', 'CB', 'CB', 'LM', 'CM', 'CM', 'CM', 'RM', 'ST', 'ST'],
  '4-2-3-1': ['GK', 'LB', 'CB', 'CB', 'RB', 'DM', 'DM', 'LAM', 'CAM', 'RAM', 'ST'],
};

String slotLabel(Formation f, int slot) => _labels[f.name]?[slot] ?? f.slots[slot].position.name.toUpperCase();
