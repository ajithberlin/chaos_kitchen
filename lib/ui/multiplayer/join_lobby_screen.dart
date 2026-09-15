import 'package:flutter/material.dart';

import '../../game/level/level_def.dart';
import '../../net/client_session.dart';
import '../../net/discovery.dart';
import '../../net/net_config.dart';
import '../../net/protocol.dart';
import '../networked_game_screen.dart';
import 'lobby_widgets.dart';

/// Guest flow: discover a room on the WiFi / hotspot (or type an address),
/// join it, ready up and wait for the host to start.
class JoinLobbyScreen extends StatefulWidget {
  const JoinLobbyScreen({super.key});

  @override
  State<JoinLobbyScreen> createState() => _JoinLobbyScreenState();
}

class _JoinLobbyScreenState extends State<JoinLobbyScreen> {
  final RoomScanner _scanner = RoomScanner();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _nameController = TextEditingController(text: 'PLAYER');

  ClientSession? _session;
  bool _connecting = false;
  String? _error;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _scanner.start();
  }

  @override
  void dispose() {
    _session?.dispose();
    _scanner.dispose();
    _addressController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _join(String host, {int port = kGamePort}) async {
    if (_connecting) return;
    setState(() {
      _connecting = true;
      _error = null;
    });
    final name = _nameController.text.trim();
    final session = ClientSession(playerName: name.isEmpty ? 'PLAYER' : name);
    try {
      await session.connect(host, port: port);
      await session.welcomed;
    } catch (_) {
      await session.dispose();
      if (!mounted) return;
      setState(() {
        _connecting = false;
        _error = 'Could not join $host:$port. Check the hotspot and try again.';
      });
      return;
    }
    if (!mounted) {
      await session.dispose();
      return;
    }
    session.lobby.addListener(_onLobbyChanged);
    setState(() {
      _session = session;
      _connecting = false;
    });
  }

  void _onLobbyChanged() {
    final session = _session;
    if (session == null || _navigated) return;
    final state = session.lobby.value;
    final levelId = state.levelId;
    if (!state.started || levelId == null) return;
    _navigated = true;
    final level = Levels.world1.firstWhere(
      (l) => l.id == levelId,
      orElse: () => Levels.world1.first,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => NetworkedGameScreen(level: level, bridge: session),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1B1B2F),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        title: Text(_session == null ? 'JOIN ROOM' : 'ROOM LOBBY'),
      ),
      body: _session == null ? _browser() : _lobby(_session!),
    );
  }

  Widget _browser() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Row(
                children: [
                  Icon(Icons.wifi_find, color: Colors.orangeAccent),
                  SizedBox(width: 8),
                  Text('ROOMS ON THIS NETWORK',
                      style: TextStyle(
                          color: Colors.orangeAccent,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 2)),
                ],
              ),
              const SizedBox(height: 12),
              ValueListenableBuilder<List<RoomInfo>>(
                valueListenable: _scanner.rooms,
                builder: (context, rooms, _) {
                  if (rooms.isEmpty) {
                    return Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: const Color(0xFF20203A),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: const Column(
                        children: [
                          SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.orangeAccent),
                          ),
                          SizedBox(height: 12),
                          Text('Scanning for rooms...',
                              style: TextStyle(color: Colors.white54)),
                          SizedBox(height: 4),
                          Text('Make sure you are on the host\'s hotspot.',
                              style:
                                  TextStyle(color: Colors.white38, fontSize: 12)),
                        ],
                      ),
                    );
                  }
                  return Column(
                    children: [
                      for (final room in rooms)
                        _roomTile(room),
                    ],
                  );
                },
              ),
              const SizedBox(height: 24),
              const Divider(color: Colors.white12),
              const SizedBox(height: 12),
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
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _addressController,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        labelText: 'Host address (e.g. 192.168.43.1)',
                        enabledBorder: OutlineInputBorder(
                            borderSide: BorderSide(color: Colors.white24)),
                        focusedBorder: OutlineInputBorder(
                            borderSide: BorderSide(color: Colors.orangeAccent)),
                      ),
                      onSubmitted: (value) => _join(value.trim()),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    height: 52,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.orangeAccent,
                        foregroundColor: Colors.black,
                      ),
                      onPressed: _connecting
                          ? null
                          : () => _join(_addressController.text.trim()),
                      child: const Text('CONNECT'),
                    ),
                  ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 16),
                Text(_error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.redAccent, fontSize: 13)),
              ],
              if (_connecting) ...[
                const SizedBox(height: 20),
                const Center(
                  child: CircularProgressIndicator(color: Colors.orangeAccent),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _roomTile(RoomInfo room) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: room.isFull ? null : () => _join(room.hostAddress, port: room.port),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF2C2C44),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: room.isFull
                  ? Colors.white12
                  : Colors.orangeAccent.withValues(alpha: 0.4),
            ),
          ),
          child: Row(
            children: [
              const Icon(Icons.meeting_room, color: Colors.orangeAccent),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(room.roomName,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold)),
                        Text('${room.hostAddress}:${room.port}',
                        style: const TextStyle(
                            color: Colors.white38, fontSize: 12)),
                  ],
                ),
              ),
              Text('${room.playerCount}/${room.maxPlayers}',
                  style: TextStyle(
                      color: room.isFull ? Colors.white38 : Colors.orangeAccent,
                      fontWeight: FontWeight.bold)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _lobby(ClientSession session) {
    return ValueListenableBuilder<LobbyState>(
      valueListenable: session.lobby,
      builder: (context, state, _) {
        final me = state.playerById(session.localPlayerId);
        final ready = me?.ready ?? false;
        return SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF20203A),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: Colors.orangeAccent.withValues(alpha: 0.4)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.meeting_room,
                            color: Colors.orangeAccent),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(state.roomName,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold)),
                        ),
                        Text('${state.count}/$kMaxPlayers',
                            style: const TextStyle(
                                color: Colors.orangeAccent,
                                fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  PlayerSlotGrid(
                    players: state.players,
                    localPlayerId: session.localPlayerId,
                    onToggleReady: session.setReady,
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    height: 52,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: ready ? Colors.white12 : Colors.orangeAccent,
                        foregroundColor: ready ? Colors.white70 : Colors.black,
                      ),
                      onPressed: () => session.setReady(!ready),
                      icon: Icon(ready ? Icons.check_circle : Icons.thumb_up),
                      label: Text(ready ? 'READY!' : 'I\'M READY',
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Waiting for the host to start the match...',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white38, fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
