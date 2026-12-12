import 'package:flutter/widgets.dart';

import 'friends_controller.dart';

/// Gives screens the [FriendsController]; null in a build or test without online features.
class OnlineScope extends InheritedNotifier<FriendsController> {
  const OnlineScope({super.key, required FriendsController controller, required super.child}) : super(notifier: controller);

  static FriendsController of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<OnlineScope>()!.notifier!;
  static FriendsController? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<OnlineScope>()?.notifier;
}
