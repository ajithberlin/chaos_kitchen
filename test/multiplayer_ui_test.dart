import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chaos_kitchen/net/net_config.dart';
import 'package:chaos_kitchen/net/protocol.dart';
import 'package:chaos_kitchen/game/systems/profile_settings_service.dart';
import 'package:chaos_kitchen/ui/components/game_top_bar.dart';
import 'package:chaos_kitchen/ui/multiplayer/join_lobby_screen.dart';
import 'package:chaos_kitchen/ui/multiplayer/lobby_widgets.dart';
import 'package:chaos_kitchen/ui/multiplayer/multiplayer_menu.dart';

Widget _wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

LobbyPlayer _player(
  int id,
  String name, {
  bool ready = false,
  bool isHost = false,
  String character = 'cat',
}) =>
    LobbyPlayer(
      id: id,
      name: name,
      character: character,
      ready: ready,
      isHost: isHost,
    );

void main() {
  group('PlayerSlotGrid', () {
    testWidgets('renders six seats with OPEN for the empty ones',
        (tester) async {
      await tester.pumpWidget(_wrap(PlayerSlotGrid(
        players: [_player(0, 'Boss', isHost: true)],
        localPlayerId: 0,
      )));

      expect(find.text('Boss'), findsOneWidget);
      expect(find.text('OPEN'), findsNWidgets(kMaxPlayers - 1));
      expect(find.text('HOST'), findsOneWidget);
    });

    testWidgets('shows READY and NOT READY badges', (tester) async {
      await tester.pumpWidget(_wrap(PlayerSlotGrid(
        players: [
          _player(0, 'Boss', isHost: true, ready: true),
          _player(1, 'ReadyGuy', ready: true),
          _player(2, 'Waiting'),
        ],
        localPlayerId: 1,
      )));

      expect(find.text('READY'), findsOneWidget);
      expect(find.text('NOT READY'), findsOneWidget);
    });

    testWidgets('tapping your own guest seat toggles ready', (tester) async {
      bool? toggled;
      await tester.pumpWidget(_wrap(PlayerSlotGrid(
        players: [
          _player(0, 'Boss', isHost: true),
          _player(1, 'Guest'),
        ],
        localPlayerId: 1,
        onToggleReady: (value) => toggled = value,
      )));

      await tester.tap(find.text('Guest'));
      await tester.pump();
      expect(toggled, isTrue);
    });

    testWidgets('the host seat is not togglable', (tester) async {
      var calls = 0;
      await tester.pumpWidget(_wrap(PlayerSlotGrid(
        players: [
          _player(0, 'Boss', isHost: true),
          _player(1, 'Guest'),
        ],
        localPlayerId: 0,
        onToggleReady: (_) => calls++,
      )));

      await tester.tap(find.text('Boss'));
      await tester.pump();
      expect(calls, 0);
    });

    testWidgets('a full room shows no OPEN seats', (tester) async {
      await tester.pumpWidget(_wrap(PlayerSlotGrid(
        players: [
          for (var i = 0; i < kMaxPlayers; i++)
            _player(i, 'P$i', isHost: i == 0),
        ],
        localPlayerId: 0,
      )));

      expect(find.text('OPEN'), findsNothing);
      expect(find.text('P5'), findsOneWidget);
    });
  });

  group('lobby widgets', () {
    testWidgets('HotspotHintCard lists join addresses', (tester) async {
      await tester.pumpWidget(_wrap(const HotspotHintCard(
        addresses: ['192.168.43.1', '10.0.0.4'],
        port: kGamePort,
      )));

      expect(find.text('192.168.43.1:$kGamePort'), findsOneWidget);
      expect(find.text('10.0.0.4:$kGamePort'), findsOneWidget);
    });

    testWidgets('HotspotHintCard explains when there is no address',
        (tester) async {
      await tester.pumpWidget(_wrap(const HotspotHintCard(
        addresses: [],
        port: kGamePort,
      )));

      expect(find.textContaining('No WiFi address detected'), findsOneWidget);
    });

    testWidgets('LobbyStat shows its label and value', (tester) async {
      await tester.pumpWidget(
        _wrap(const LobbyStat(label: 'PLAYERS', value: '3/$kMaxPlayers')),
      );

      expect(find.text('PLAYERS'), findsOneWidget);
      expect(find.text('3/6'), findsOneWidget);
    });
  });

  group('multiplayer menu', () {
    testWidgets('offers host and join', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: MultiplayerMenuScreen()));

      expect(find.text('HOST GAME'), findsOneWidget);
      expect(find.text('JOIN GAME'), findsOneWidget);
      expect(find.textContaining('How it works'), findsOneWidget);
    });

    testWidgets('fills the viewport without a vertical page scroll',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1434, 660));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(const MaterialApp(home: MultiplayerMenuScreen()));
      await tester.pump();

      expect(
        find.byWidgetPredicate(
          (widget) => widget is Scrollable && widget.axis == Axis.vertical,
        ),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('multiplayer-sticker')), findsNothing);
    });

    testWidgets('JOIN GAME opens the join screen', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: MultiplayerMenuScreen()));

      await tester.tap(find.text('JOIN GAME'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(JoinLobbyScreen), findsOneWidget);
      expect(find.text('SCAN QR TO JOIN'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });
  });

  group('join screen', () {
    testWidgets('shows scan, nearby rooms and connectivity status',
        (tester) async {
      await tester.pumpWidget(const MaterialApp(home: JoinLobbyScreen()));
      await tester.pump();

      expect(find.text('SCAN QR TO JOIN'), findsOneWidget);
      expect(find.text('ROOMS NEARBY'), findsOneWidget);
      expect(find.text('Looking for rooms...'), findsOneWidget);
      expect(find.text('No network'), findsOneWidget);
      // Same pixel top bar as the home screen keeps the flow visually joined.
      expect(find.byType(GameTopBar), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });

    testWidgets('manual entry defaults to the chef profile name',
        (tester) async {
      await tester.pumpWidget(const MaterialApp(home: JoinLobbyScreen()));
      await tester.pump();

      await tester.tap(find.text('Can\'t scan? Enter details'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      final field = tester.widget<TextField>(find.byType(TextField).first);
      expect(
        field.controller?.text,
        ProfileSettingsService.instance.chefName,
      );

      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });

    testWidgets('manual entry expands to name and address fields',
        (tester) async {
      await tester.pumpWidget(const MaterialApp(home: JoinLobbyScreen()));
      await tester.pump();

      expect(find.text('Your name'), findsNothing);

      await tester.tap(find.text('Can\'t scan? Enter details'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Your name'), findsOneWidget);
      expect(find.text('Host address (e.g. 192.168.43.1)'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });
  });
}
