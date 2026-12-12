import 'package:flutter/widgets.dart';

import 'account_link.dart';

/// Gives the Coach screen the [AccountLink]; null in a build or test without online features.
class AccountScope extends InheritedNotifier<AccountLink> {
  const AccountScope({super.key, required AccountLink link, required super.child}) : super(notifier: link);

  static AccountLink? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AccountScope>()?.notifier;
}
