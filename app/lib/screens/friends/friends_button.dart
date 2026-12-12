import 'package:material_ui/material_ui.dart';

import '../../online/online_scope.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';

/// Two-person button for the Home header with a badge of pending requests. It reloads the requests
/// when the screen opens. Absent in a build without online features.
class FriendsButton extends StatefulWidget {
  const FriendsButton({super.key});

  @override
  State<FriendsButton> createState() => _FriendsButtonState();
}

class _FriendsButtonState extends State<FriendsButton> {
  var _asked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final f = OnlineScope.maybeOf(context);
    if (f == null || _asked) return;
    _asked = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => f.refresh());
  }

  @override
  Widget build(BuildContext context) {
    final f = OnlineScope.maybeOf(context);
    if (f == null) return const SizedBox.shrink();
    final n = f.pending;
    return Semantics(
      button: true,
      excludeSemantics: true, // the label already says the count
      label: n == 0 ? 'Friends' : 'Friends, $n requests',
      child: GestureDetector(
        onTap: () => Navigator.of(context).pushNamed('/friends'),
        behavior: HitTestBehavior.opaque,
        child: Stack(clipBehavior: Clip.none, children: [
          Container(
            width: 46,
            height: 38,
            alignment: Alignment.center,
            decoration: charcoalDecoration(raised: true),
            child: const Icon(Icons.people_alt_rounded, size: 26, color: T.inkOnDark),
          ),
          if (n > 0)
            Positioned(
              right: -6,
              top: -6,
              child: Container(
                constraints: const BoxConstraints(minWidth: 20),
                height: 20,
                padding: const EdgeInsets.symmetric(horizontal: 5),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: T.resultLoss, borderRadius: BorderRadius.circular(10), boxShadow: raisedShadow),
                child: Text('$n', style: barlow(T.fontCaption, 800, color: T.inkOnDark, height: 1)),
              ),
            ),
        ]),
      ),
    );
  }
}
