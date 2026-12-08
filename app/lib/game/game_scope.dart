import 'package:flutter/widgets.dart';

import 'game_controller.dart';

/// Gives every screen the [GameController]; dependents rebuild when it notifies.
class GameScope extends InheritedNotifier<GameController> {
  const GameScope({super.key, required GameController controller, required super.child}) : super(notifier: controller);

  static GameController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GameScope>()!.notifier!;

  /// Null outside a game (widget previews and tests of single widgets).
  static GameController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GameScope>()?.notifier;
}
