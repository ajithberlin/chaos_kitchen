import 'dart:math';

import 'package:flutter/material.dart';

import '../../game/level/level_def.dart';
import '../../net/discovery.dart';
import '../../net/host_session.dart';
import '../../net/net_config.dart';
import '../../net/protocol.dart';
import '../networked_game_screen.dart';
import 'lobby_widgets.dart';

/// Host flow: name the room, open it on the hotspot, wait for up to five
/// guests, then start the match.
class HostLobbyScreen extends StatefulWidget {
  const HostLobbyScreen({super.key});

  @override
  State<HostLobbyScreen> createState() => _HostLobbyScreenState();
}

class _HostLobbyScreenState extends State<HostLobbyScreen> {
  final TextEditingController _nameController = TextEditingController(text: 'HOST');
  late final String _roomName;
  HostSession? _session;
  List<String> _addresses = const <String>[];
  String? _error;
  bool _opening = false;
  LevelDef _level = Levels.world1.first;

  @override
  void initState() {
    super.initState();
    _roomName = 'CHAOS ROOM ${100 + Random().nextInt(900)}';
  }

  @override
  void dispose() {
    _session?.dispose();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _openRoom() async {
    if (_opening) return;
    setState(() {
      _opening = true;
      _error = null;
    });
    final name = _nameController.text.trim();
    final session = HostSession(
      roomName: _roomName,
      hostName: name.isEmpty ? 'HOST' : name,
      hostCharacter: characterForSlot(0),
    );
    try {
      await session.start();
    } catch (_) {
      await session.dispose();
      if (!mounted) return;
      setState(() {
        _opening = false;
        _error = 'Could not open the room on port $kGamePort. '
            'Is another room already open?';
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

  void _start(LobbyState state) {
    final session = _session;
    if (session == null) return;
    session.startMatch(_level.id);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NetworkedGameScreen(level: _level, bridge: session),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1B1B2F),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        title: Text(_session == null ? 'HOST ROOM' : _roomName),
      ),
      body: _session == null ? _setup() : _lobby(_session!),
    );
  }

  Widget _setup() {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.wifi_tethering,
                  color: Colors.orangeAccent, size: 56),
              const SizedBox(height: 12),
              Text(
                _roomName,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: Colors.orangeAccent,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 2),
              ),
              const SizedBox(height: 24),
              TextField(
                controller: _nameController,
                maxLength: 12,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Your name',
                  counterText: '',
                  enabledBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: Colors.white24)),
                  focusedBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: Colors.orangeAccent)),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                height: 52,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orangeAccent,
                    foregroundColor: Colors.black,
                  ),
                  onPressed: _opening ? null : _openRoom,
                  icon: const Icon(Icons.play_arrow),
                  label: Text(_opening ? 'OPENING...' : 'OPEN ROOM',
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 16),
                Text(_error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.redAccent, fontSize: 13)),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _lobby(HostSession session) {
    return ValueListenableBuilder<LobbyState>(
      valueListenable: session.lobby,
      builder: (context, state, _) {
        return SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  HotspotHintCard(addresses: _addresses, port: kGamePort),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      LobbyStat(label: 'PLAYERS', value: '${state.count}/$kMaxPlayers'),
                      const LobbyStat(label: 'MODE', value: 'HOTSPOT / LAN'),
                      LobbyStat(label: 'STATUS', value: state.count > 1 ? 'WAITING' : 'ALONE'),
                    ],
                  ),
                  const SizedBox(height: 20),
                  PlayerSlotGrid(
                    players: state.players,
                    localPlayerId: session.localPlayerId,
                  ),
                  const SizedBox(height: 24),
                  _levelPicker(),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 52,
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
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Guests must be READY before you can start.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white38, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        );
      },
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
            for (final level in Levels.world1)
              DropdownMenuItem<LevelDef>(
                value: level,
                child: Text('${level.id}  ·  ${level.name}'),
              ),
          ],
          onChanged: (value) {
            if (value != null) setState(() => _level = value);
          },
        ),
      ),
    );
  }
}
