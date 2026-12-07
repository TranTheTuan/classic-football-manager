import 'package:material_ui/material_ui.dart';

import '../screens/match/event_text.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// One key-moment row: minute box, icon, title and detail. Goals sit on gold.
class EventTile extends StatelessWidget {
  final int minute;
  final EventLine line;
  const EventTile({super.key, required this.minute, required this.line});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.fromLTRB(4, 4, 8, 4),
        decoration: rowDecoration(highlight: line.goal),
        child: Row(children: [
          Container(
            width: 38,
            height: 30,
            alignment: Alignment.center,
            decoration: charcoalDecoration(radius: T.radiusSm),
            child: Text("$minute'", style: barlow(T.fontBody, 800, color: T.accentNeon)),
          ),
          const SizedBox(width: 8),
          line.iconWidget(26),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(line.title.toUpperCase(), style: barlow(T.fontBody, 800, height: 1.1), maxLines: 1, overflow: TextOverflow.ellipsis),
              if (line.subtitle.isNotEmpty)
                Text(line.subtitle, style: barlow(T.fontLabel, 600, color: line.goal ? T.inkStrong : T.inkMuted, height: 1.1),
                    maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
        ]),
      );
}
