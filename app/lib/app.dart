import 'package:material_ui/material_ui.dart';

import 'game/auto_save.dart';
import 'game/game_controller.dart';
import 'game/game_scope.dart';
import 'screens/club/club_screen.dart';
import 'screens/coach/coach_screen.dart';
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

/// The app. With [autoSave] the game is written after changes and when the app is paused;
/// [notice] (e.g. an unreadable save) shows once after the first frame.
class CfmApp extends StatefulWidget {
  final GameController controller;
  final AutoSave? autoSave;
  final String? notice;
  const CfmApp({super.key, required this.controller, this.autoSave, this.notice});

  @override
  State<CfmApp> createState() => _CfmAppState();
}

final messengerKey = GlobalKey<ScaffoldMessengerState>();

/// Shows a one-line notice at the bottom of the current screen.
void showNotice(String text) => messengerKey.currentState?.showSnackBar(SnackBar(content: Text(text)));

class _CfmAppState extends State<CfmApp> {
  AppLifecycleListener? _life;

  @override
  void initState() {
    super.initState();
    final save = widget.autoSave;
    if (save != null) _life = AppLifecycleListener(onPause: save.flush, onDetach: save.flush);
    final notice = widget.notice;
    if (notice != null) WidgetsBinding.instance.addPostFrameCallback((_) => showNotice(notice));
  }

  @override
  void dispose() {
    _life?.dispose();
    super.dispose();
  }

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
      '/club' => const ClubScreen(),
      '/coach' => const CoachScreen(),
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
        controller: widget.controller,
        child: MaterialApp(
          scaffoldMessengerKey: messengerKey,
          title: 'Classic Football Manager',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          onGenerateRoute: _route,
        ),
      );
}
