import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';

/// Countries the user can pick for the club and the coach (names only; no flag assets).
const countries = [
  'Argentina', 'Australia', 'Belgium', 'Brazil', 'Canada', 'Croatia', 'Denmark', 'England', 'France',
  'Germany', 'Italy', 'Japan', 'Mexico', 'Netherlands', 'Nigeria', 'Norway', 'Portugal', 'Scotland',
  'Senegal', 'South Korea', 'Spain', 'Sweden', 'United States', 'Uruguay', 'Vietnam', 'Wales',
];

String formatDate(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}/${two(d.month)}/${d.year}';
}

/// `-` for values the game does not track yet or that are empty.
String orDash(Object? v) => v == null || (v is String && v.isEmpty) ? '-' : '$v';

/// Labelled text input on charcoal; [error] shows under the field.
class ProfileField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final int maxLength;
  final String? error;
  final ValueChanged<String>? onChanged;
  const ProfileField(this.label, this.controller, {super.key, required this.maxLength, this.error, this.onChanged});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: AppText.columnHeader),
        const SizedBox(height: T.spaceXs),
        TextField(
          controller: controller,
          maxLength: maxLength,
          onChanged: onChanged,
          style: AppText.onDark,
          cursorColor: T.accentNeon,
          decoration: InputDecoration(
            isDense: true,
            counterText: '',
            filled: true,
            fillColor: T.panelHeaderRaised,
            prefixIcon: const Icon(Icons.edit, size: 16, color: T.accentGold),
            prefixIconConstraints: const BoxConstraints(minWidth: 32),
            contentPadding: const EdgeInsets.symmetric(horizontal: T.spaceSm, vertical: T.spaceSm),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(T.radiusSm), borderSide: BorderSide.none),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(T.radiusSm), borderSide: const BorderSide(color: T.accentNeon)),
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(error!, style: AppText.onDarkMuted.copyWith(color: T.resultLoss)),
          ),
      ]);
}

/// Labelled country picker in the same style as [ProfileField].
class CountryField extends StatelessWidget {
  final String label, value;
  final ValueChanged<String> onChanged;
  const CountryField(this.label, this.value, this.onChanged, {super.key});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: AppText.columnHeader),
        const SizedBox(height: T.spaceXs),
        PopupMenuButton<String>(
          tooltip: label,
          onSelected: onChanged,
          itemBuilder: (_) => [for (final c in countries) PopupMenuItem(value: c, height: 36, child: Text(c))],
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: T.spaceSm),
            decoration: BoxDecoration(color: T.panelHeaderRaised, borderRadius: BorderRadius.circular(T.radiusSm)),
            child: Row(children: [
              const Icon(Icons.expand_more, size: 18, color: T.inkOnDarkMuted),
              const SizedBox(width: T.spaceSm),
              Expanded(child: Text(value.toUpperCase(), style: AppText.onDark, maxLines: 1, overflow: TextOverflow.ellipsis)),
            ]),
          ),
        ),
      ]);
}

/// Light rows in two columns, label left and value right, as in the club and coach panels.
class InfoGrid extends StatelessWidget {
  final List<(String, Widget)> rows;
  final double rowHeight;
  const InfoGrid(this.rows, {super.key, this.rowHeight = 30});

  static Widget text(String v) => Text(v, style: AppText.row, maxLines: 1, overflow: TextOverflow.ellipsis);

  @override
  Widget build(BuildContext context) {
    final half = (rows.length + 1) ~/ 2;
    Widget column(Iterable<(String, Widget)> rs) => Expanded(
          child: Column(children: [
            for (final (k, v) in rs)
              Container(
                height: rowHeight,
                padding: const EdgeInsets.symmetric(horizontal: T.spaceMd),
                decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: T.panelRowEdge))),
                child: Row(children: [
                  Text('$k:', style: AppText.rowStrong),
                  const SizedBox(width: T.spaceSm),
                  Expanded(child: Align(alignment: Alignment.centerRight, child: v)),
                ]),
              ),
          ]),
        );
    return Container(
      color: T.panelRowTop,
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        column(rows.take(half)),
        const SizedBox(width: T.spaceMd),
        column(rows.skip(half)),
      ]),
    );
  }
}
