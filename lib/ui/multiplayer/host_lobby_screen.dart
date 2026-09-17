import 'dart:math';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../game/level/level_def.dart';
import '../../game/systems/match_balance.dart';
import '../../game/registry/content_database.dart';
import '../../net/discovery.dart';
import '../../net/host_session.dart';
import '../../net/net_config.dart';
import '../../net/protocol.dart';
import '../networked_game_screen.dart';
import 'lobby_widgets.dart';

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
  HostSession? _session;
  List<String> _addresses = const <String>[];
  String? _error;
  bool _opening = false;
  GameDifficulty _difficulty = GameDifficulty.normal;
  LevelDef _level = ContentDatabase.instance!.levels.all.first;

  @override
  void initState() {
    super.initState();
    _roomName = 'CHAOS ROOM ${100 + Random().nextInt(900)}';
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
      hostName: 'HOST',
      hostCharacter: characterForSlot(0),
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

  void _start(LobbyState state) async {
    final session = _session;
    if (session == null) return;
    session.startMatch(_level.id, difficulty: _difficulty);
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
    return Scaffold(
      backgroundColor: const Color(0xFF1B1B2F),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        title: Text(_session == null ? 'HOST GAME' : _roomName),
      ),
      body: _body(),
    );
  }

  Widget _body() {
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline,
                  color: Colors.redAccent, size: 48),
              const SizedBox(height: 12),
              Text(_error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70)),
              const SizedBox(height: 20),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orangeAccent,
                  foregroundColor: Colors.black,
                ),
                onPressed: _openRoom,
                child: const Text('TRY AGAIN'),
              ),
            ],
          ),
        ),
      );
    }
    if (_session == null) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.orangeAccent),
      );
    }
    return ValueListenableBuilder<LobbyState>(
      valueListenable: _session!.lobby,
      builder: (context, state, _) => _lobby(_session!, state),
    );
  }

  Widget _lobby(HostSession session, LobbyState state) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _qrCard(),
              const SizedBox(height: 20),
              Row(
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
              const SizedBox(height: 20),
              PlayerSlotGrid(
                players: state.players,
                localPlayerId: session.localPlayerId,
              ),
              const SizedBox(height: 24),
              _levelPicker(),
              DropdownButton<GameDifficulty>(
                value: _difficulty,
                dropdownColor: const Color(0xFF2C2C44),
                style: const TextStyle(color: Colors.white),
                items: [
                  for (final d in GameDifficulty.values)
                    DropdownMenuItem(
                        value: d, child: Text(d.name.toUpperCase()))
                ],
                onChanged: state.started
                    ? null
                    : (value) {
                        if (value == null) return;
                        setState(() => _difficulty = value);
                        session.configureMatch(_level.id, difficulty: value);
                      },
              ),
              if (state.matchConfig != null)
                Text(
                    '${_difficulty.name.toUpperCase()} · ${state.count} chefs · '
                    'Dish targets: ${(state.matchConfig!['dishTargets'] as List).join(' / ')}',
                    style: const TextStyle(color: Colors.white70)),
              const SizedBox(height: 16),
              SizedBox(
                height: 56,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: state.canStart && !state.started
                        ? Colors.orangeAccent
                        : Colors.white12,
                    foregroundColor: state.canStart && !state.started
                        ? Colors.black
                        : Colors.white38,
                  ),
                  onPressed: state.canStart && !state.started
                      ? () => _start(state)
                      : null,
                  icon: const Icon(Icons.rocket_launch),
                  label: const Text('START MATCH',
                      style:
                          TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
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
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF20203A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.orangeAccent.withValues(alpha: 0.4)),
      ),
      child: Column(
        children: [
          const Text('SCAN TO JOIN',
              style: TextStyle(
                  color: Colors.orangeAccent,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 3)),
          const SizedBox(height: 4),
          const Text('Friends point their camera here',
              style: TextStyle(color: Colors.white54, fontSize: 12)),
          const SizedBox(height: 16),
          if (hasAddress)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: QrImageView(
                data: encodeJoinTarget(_addresses.first, port),
                size: 180,
                backgroundColor: Colors.white,
              ),
            )
          else
            const SizedBox(
              height: 180,
              child: Center(
                child: Text(
                  'No WiFi address yet.\nTurn on WiFi or a hotspot.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white54),
                ),
              ),
            ),
          const SizedBox(height: 16),
          if (hasAddress)
            SelectableText(
              'Or type: ${_addresses.map((a) => '$a:$port').join('  ·  ')}',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
          const SizedBox(height: 8),
          const Text(
            'On a hotspot with no internet? Everyone joins the host\'s hotspot '
            'and scans this code.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white38, fontSize: 11, height: 1.4),
          ),
        ],
      ),
    );
  }

  Widget _levelPicker() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF2C2C44),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white24),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<LevelDef>(
          value: _level,
          isExpanded: true,
          dropdownColor: const Color(0xFF2C2C44),
          iconEnabledColor: Colors.orangeAccent,
          style: const TextStyle(color: Colors.white),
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
