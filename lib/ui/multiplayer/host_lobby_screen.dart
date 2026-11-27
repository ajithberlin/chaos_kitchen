import 'dart:math';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../game/level/level_def.dart';
import '../../game/registry/content_database.dart';
import '../../game/systems/match_balance.dart';
import '../../game/systems/profile_settings_service.dart';
import '../../net/discovery.dart';
import '../../net/host_session.dart';
import '../../net/net_config.dart';
import '../../net/protocol.dart';
import '../components/pixel_nine_slice_button.dart';
import '../generated/shift_buttons.g.dart';
import '../networked_game_screen.dart';
import '../pixel_ui.dart';
import 'lobby_widgets.dart';
import 'multiplayer_shell.dart';

/// Host flow, kept to one screen: the room opens automatically, shows a QR
/// code friends can scan, fills up to six seats, then starts the match.
class HostLobbyScreen extends StatefulWidget {
  const HostLobbyScreen({super.key, this.port = kGamePort});

  /// TCP port for the room; overridable so tests can use an ephemeral port.
  final int port;

  @override
  State<HostLobbyScreen> createState() => _HostLobbyScreenState();
}

class _HostLobbyScreenState extends State<HostLobbyScreen> {
  late final String _roomName;
  late final String _hostCharacter;
  HostSession? _session;
  List<String> _addresses = const <String>[];
  String? _error;
  bool _opening = false;
  final GameDifficulty _difficulty = ProfileSettingsService.instance.difficulty;
  LevelDef _level = ContentDatabase.instance!.levels.all.first;

  @override
  void initState() {
    super.initState();
    _roomName = 'CHAOS ROOM ${100 + Random().nextInt(900)}';
    _hostCharacter = networkCharacter(
      ProfileSettingsService.instance.avatar.id,
      0,
    );
    _openRoom();
  }

  @override
  void dispose() {
    _session?.dispose();
    super.dispose();
  }

  Future<void> _openRoom() async {
    if (_opening) return;
    setState(() {
      _opening = true;
      _error = null;
    });
    final session = HostSession(
      roomName: _roomName,
      hostName: ProfileSettingsService.instance.chefName,
      hostCharacter: _hostCharacter,
      port: widget.port,
    );
    try {
      await session.start();
      session.configureMatch(_level.id, difficulty: _difficulty);
    } catch (_) {
      await session.dispose();
      if (!mounted) return;
      setState(() {
        _opening = false;
        _error = 'Could not open the room. Is another room already open?';
      });
      return;
    }
    final addresses = await localIPv4Addresses();
    if (!mounted) {
      await session.dispose();
      return;
    }
    setState(() {
      _session = session;
      _addresses = addresses;
      _opening = false;
    });
  }

  Future<void> _start(LobbyState state) async {
    final session = _session;
    if (session == null) return;
    try {
      session.startMatch(_level.id, difficulty: _difficulty);
    } on StateError {
      return;
    }
    if (!session.lobby.value.started) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NetworkedGameScreen(level: _level, bridge: session),
      ),
    );
    if (mounted) await session.returnToLobby();
  }

  @override
  Widget build(BuildContext context) {
    return MultiplayerShell(
      title: 'HOST GAME',
      subtitle: _session == null ? 'ROOM LOBBY' : _roomName,
      child: _body(),
    );
  }

  Widget _body() {
    if (_error != null) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: MultiplayerPanel(
            accent: KitchenPalette.tomato,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.wifi_off_rounded,
                    color: KitchenPalette.tomato, size: 44),
                const SizedBox(height: 12),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: KitchenPalette.cream,
                    fontFamily: 'monospace',
                    fontSize: 12.5,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 18),
                PixelNineSliceButton(
                  label: 'TRY AGAIN',
                  states: ShiftButtons.byComponentAndState['btn_primary']!,
                  width: 160,
                  height: 42,
                  onPressed: _openRoom,
                ),
              ],
            ),
          ),
        ),
      );
    }
    if (_session == null) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 220,
              child: PixelMeter(
                value: 0.7,
                color: KitchenPalette.ember,
                height: 6,
              ),
            ),
            SizedBox(height: 14),
            Text(
              'OPENING ROOM...',
              style: TextStyle(
                color: KitchenPalette.butter,
                fontFamily: 'monospace',
                fontSize: 11,
                fontWeight: FontWeight.w900,
                letterSpacing: 2.4,
              ),
            ),
          ],
        ),
      );
    }
    return ValueListenableBuilder<LobbyState>(
      valueListenable: _session!.lobby,
      builder: (context, state, _) => _lobby(_session!, state),
    );
  }

  Widget _lobby(HostSession session, LobbyState state) {
    return SingleChildScrollView(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _qrCard(),
              const SizedBox(height: 16),
              MultiplayerPanel(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    LobbyStat(
                        label: 'PLAYERS', value: '${state.count}/$kMaxPlayers'),
                    const LobbyStat(label: 'MODE', value: 'WIFI / HOTSPOT'),
                    LobbyStat(
                        label: 'STATUS',
                        value: state.count > 1 ? 'WAITING' : 'ALONE'),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              PlayerSlotGrid(
                players: state.players,
                localPlayerId: session.localPlayerId,
              ),
              const SizedBox(height: 20),
              _levelPicker(),
              if (state.matchConfig != null) ...[
                const SizedBox(height: 12),
                Text(
                  '${_difficulty.name.toUpperCase()} · ${state.count} chefs · '
                  'Dish targets: ${(state.matchConfig!['dishTargets'] as List).join(' / ')}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: KitchenPalette.smoke,
                    fontFamily: 'monospace',
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
              const SizedBox(height: 18),
              Center(
                child: PixelNineSliceButton(
                  label: 'START MATCH',
                  states: ShiftButtons.byComponentAndState['btn_primary']!,
                  width: 230,
                  height: 48,
                  fontSize: 14,
                  showFocusCorners: true,
                  leadingIcon: const Icon(
                    Icons.rocket_launch_rounded,
                    color: Color(0xFF1E1724),
                    size: 18,
                  ),
                  onPressed: state.canStart && !state.started
                      ? () => _start(state)
                      : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _qrCard() {
    final hasAddress = _addresses.isNotEmpty;
    final port = _session?.boundPort ?? widget.port;
    return MultiplayerPanel(
      accent: KitchenPalette.butter,
      child: Column(
        children: [
          const MultiplayerSectionLabel(
            label: 'SCAN TO JOIN',
            icon: Icons.qr_code_2_rounded,
          ),
          const SizedBox(height: 4),
          const Text(
            'Friends point their camera at the code',
            style: TextStyle(
              color: KitchenPalette.smoke,
              fontFamily: 'monospace',
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 14),
          if (hasAddress)
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                    color: KitchenPalette.butter.withValues(alpha: 0.8),
                    width: 2),
              ),
              child: QrImageView(
                data: encodeJoinTarget(_addresses.first, port),
                size: 168,
                backgroundColor: Colors.white,
              ),
            )
          else
            const SizedBox(
              height: 168,
              child: Center(
                child: Text(
                  'No WiFi address yet.\nTurn on WiFi or a hotspot.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: KitchenPalette.smoke,
                    fontFamily: 'monospace',
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
              ),
            ),
          const SizedBox(height: 14),
          if (hasAddress)
            SelectableText(
              'Or type: ${_addresses.map((a) => '$a:$port').join('  ·  ')}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: KitchenPalette.cream,
                fontFamily: 'monospace',
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          const SizedBox(height: 8),
          const Text(
            'On a hotspot with no internet? Everyone joins the host\'s hotspot '
            'and scans this code.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: KitchenPalette.smoke,
              fontFamily: 'monospace',
              fontSize: 10.5,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  Widget _levelPicker() {
    return MultiplayerPanel(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      accent: KitchenPalette.mint,
      child: DropdownButtonHideUnderline(
        child: DropdownButton<LevelDef>(
          value: _level,
          isExpanded: true,
          dropdownColor: KitchenPalette.inkRaised,
          iconEnabledColor: KitchenPalette.butter,
          style: const TextStyle(
            color: KitchenPalette.cream,
            fontFamily: 'monospace',
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
          items: [
            for (final level in ContentDatabase.instance!.levels.all)
              DropdownMenuItem<LevelDef>(
                value: level,
                child: Text('${level.id}  ·  ${level.name}'),
              ),
          ],
          onChanged: (value) {
            if (value != null && !(_session?.lobby.value.started ?? false)) {
              setState(() => _level = value);
              _session?.configureMatch(value.id, difficulty: _difficulty);
            }
          },
        ),
      ),
    );
  }
}
