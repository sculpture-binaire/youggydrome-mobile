import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:youggydrome_mobile/features/player/presentation/bloc/player_cubit.dart';
import 'package:youggydrome_mobile/features/player/presentation/widgets/mini_player.dart';
import 'package:youggydrome_mobile/features/player/presentation/widgets/player_dock.dart';

class MockPlayerCubit extends MockCubit<PlayerState> implements PlayerCubit {}

void main() {
  testWidgets('sans titre chargé, le socle n’occupe aucune place',
      (WidgetTester tester) async {
    final MockPlayerCubit player = MockPlayerCubit();
    whenListen(player, const Stream<PlayerState>.empty(), initialState: const PlayerState());

    await tester.pumpWidget(
      BlocProvider<PlayerCubit>.value(
        value: player,
        child: const MaterialApp(
          home: Scaffold(body: SizedBox.shrink(), bottomNavigationBar: PlayerDock()),
        ),
      ),
    );

    expect(find.byType(MiniPlayer), findsNothing);
    expect(find.byType(SafeArea), findsNothing);
    expect(tester.getSize(find.byType(PlayerDock)).height, 0);
  });
}
