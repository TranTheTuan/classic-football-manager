import 'package:material_ui/material_ui.dart';

import 'game/game_controller.dart';
import 'game/game_scope.dart';
import 'screens/home/home_screen.dart';
import 'screens/match/match_screen.dart';
import 'screens/result/result_screen.dart';
import 'screens/squad/squad_screen.dart';
import 'screens/table/table_screen.dart';
import 'screens/training/choose_exercises_screen.dart';
import 'screens/training/choose_players_screen.dart';
import 'screens/training/training_hub_screen.dart';
import 'screens/transfers/auction_list_screen.dart';
import 'theme/app_theme.dart';

class CfmApp extends StatelessWidget {
  final GameController controller;
  const CfmApp({super.key, required this.controller});

  Route<dynamic> _route(RouteSettings s) {
    final Widget page = switch (s.name) {
      '/table' => const TableScreen(),
      '/squad' => const SquadScreen(),
      '/match' => const MatchScreen(),
      '/result' => const ResultScreen(),
      '/training' => const TrainingHubScreen(),
      '/training/players' => const ChoosePlayersScreen(),
      '/training/exercises' => const ChooseExercisesScreen(),
      '/transfers' => const AuctionListScreen(),
      _ => const HomeScreen(),
    };
    return PageRouteBuilder(
      settings: s,
      pageBuilder: (_, _, _) => page,
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
    );
  }

  @override
  Widget build(BuildContext context) => GameScope(
        controller: controller,
        child: MaterialApp(
          title: 'Classic Football Manager',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          onGenerateRoute: _route,
        ),
      );
}
