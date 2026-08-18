import 'package:audio_service/audio_service.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:youggydrome_mobile/features/player/presentation/bloc/player_cubit.dart';
import 'package:youggydrome_mobile/features/player/presentation/widgets/play_collection_button.dart';
import 'package:youggydrome_mobile/shared/cast/cast_cubit.dart';
import 'package:youggydrome_mobile/shared/cast/cast_models.dart';

class MockPlayerCubit extends MockCubit<PlayerState> implements PlayerCubit {}

class MockCastCubit extends MockCubit<CastState> implements CastCubit {}

MediaItem itemOf(String songId) => MediaItem(
      id: 'https://example/stream/$songId',
      title: 'Titre $songId',
      extras: <String, dynamic>{'songId': songId},
    );

void main() {
  late MockPlayerCubit player;
  late MockCastCubit cast;
  late int playCount;

  void givenPlayer(PlayerState state) {
    whenListen(player, const Stream<PlayerState>.empty(), initialState: state);
  }

  void givenCast(CastState state) {
    whenListen(cast, const Stream<CastState>.empty(), initialState: state);
  }

  setUp(() {
    player = MockPlayerCubit();
    cast = MockCastCubit();
    playCount = 0;
    when(() => player.togglePlayPause()).thenAnswer((_) async {});
    when(() => cast.toggleRemotePlayPause()).thenAnswer((_) async {});
    givenCast(const CastState());
  });

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: <BlocProvider<dynamic>>[
          BlocProvider<PlayerCubit>.value(value: player),
          BlocProvider<CastCubit>.value(value: cast),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: PlayCollectionButton(
              songIds: const <String>['s1', 's2'],
              onPlay: () => playCount++,
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('sans lecture en cours, le bouton propose « Écouter »', (WidgetTester tester) async {
    givenPlayer(const PlayerState());
    await pump(tester);

    expect(find.text('Écouter'), findsOneWidget);
    await tester.tap(find.text('Écouter'));
    expect(playCount, 1);
    verifyNever(() => player.togglePlayPause());
  });

  testWidgets('quand la collection joue, le bouton affiche « Pause »', (WidgetTester tester) async {
    givenPlayer(PlayerState(current: itemOf('s2'), playing: true));
    await pump(tester);

    expect(find.text('Pause'), findsOneWidget);
    expect(find.byIcon(Icons.pause_rounded), findsOneWidget);
    await tester.tap(find.text('Pause'));
    verify(() => player.togglePlayPause()).called(1);
    expect(playCount, 0);
  });

  testWidgets('collection en pause : le bouton propose « Reprendre »',
      (WidgetTester tester) async {
    givenPlayer(PlayerState(current: itemOf('s1')));
    await pump(tester);

    expect(find.text('Reprendre'), findsOneWidget);
    await tester.tap(find.text('Reprendre'));
    verify(() => player.togglePlayPause()).called(1);
  });

  testWidgets('un titre étranger à la collection ne transforme pas le bouton',
      (WidgetTester tester) async {
    givenPlayer(PlayerState(current: itemOf('autre'), playing: true));
    await pump(tester);

    expect(find.text('Écouter'), findsOneWidget);
    await tester.tap(find.text('Écouter'));
    expect(playCount, 1);
  });

  testWidgets('en diffusion Cast, le bouton suit l’état du récepteur',
      (WidgetTester tester) async {
    givenPlayer(PlayerState(current: itemOf('s1')));
    givenCast(const CastState(
      connection: CastConnection.connected,
      deviceName: 'Salon',
      remotePlaying: true,
    ));
    await pump(tester);

    expect(find.text('Pause'), findsOneWidget);
    await tester.tap(find.text('Pause'));
    verify(() => cast.toggleRemotePlayPause()).called(1);
    verifyNever(() => player.togglePlayPause());
  });

  testWidgets('une collection vide désactive le bouton', (WidgetTester tester) async {
    givenPlayer(const PlayerState());
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: <BlocProvider<dynamic>>[
          BlocProvider<PlayerCubit>.value(value: player),
          BlocProvider<CastCubit>.value(value: cast),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: PlayCollectionButton(songIds: <String>[], onPlay: null),
          ),
        ),
      ),
    );

    final TextButton button = tester.widget(find.byType(TextButton));
    expect(button.onPressed, isNull);
  });
}
