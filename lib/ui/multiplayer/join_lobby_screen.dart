import 'package:flutter/material.dart';

import '../../game/registry/content_database.dart';
import '../../net/client_session.dart';
import '../../net/connectivity.dart';
import '../../net/discovery.dart';
import '../../net/net_config.dart';
import '../../net/protocol.dart';
import '../networked_game_screen.dart';
import 'lobby_widgets.dart';
import 'qr_scan_screen.dart';

/// Guest flow, kept to one screen: scan the host's QR (or tap a room that
/// showed up automatically), then ready up.
class JoinLobbyScreen extends StatefulWidget {
  const JoinLobbyScreen({super.key});

  @override
  State<JoinLobbyScreen> createState() => _JoinLobbyScreenState();
}

class _JoinLobbyScreenState extends State<JoinLobbyScreen> {
  final RoomScanner _scanner = RoomScanner();
  final ConnectivityWatcher _connectivity = ConnectivityWatcher();
  final TextEditingController _nameController =
      TextEditingController(text: 'PLAYER');
  final TextEditingController _addressController = TextEditingController();

  ClientSession? _session;
  bool _connecting = false;
  String? _error;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _scanner.start();
    _connectivity.start();
  }

  @override
  void dispose() {
    _session?.dispose();
    _scanner.dispose();
    _connectivity.dispose();
    _nameController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    final target = await Navigator.of(context).push<JoinTarget>(
      MaterialPageRoute<JoinTarget>(builder: (_) => const QrScanScreen()),
    );
    if (target == null || !mounted) return;
    await _join(target.address, port: target.port);
  }

  Future<void> _join(String host, {int port = kGamePort}) async {
    if (_connecting || host.trim().isEmpty) return;
    setState(() {
      _connecting = true;
      _error = null;
    });
    final name = _nameController.text.trim();
    final session = ClientSession(playerName: name.isEmpty ? 'PLAYER' : name);
    try {
      await session.connect(host.trim(), port: port);
      await session.welcomed;
    } catch (_) {
      await session.dispose();
      if (!mounted) return;
      setState(() {
        _connecting = false;
        _error =
            'Could not join $host:$port. Move closer to the host and retry.';
      });
      return;
    }
    if (!mounted) {
      await session.dispose();
      return;
    }
    session.lobby.addListener(_onLobbyChanged);
    await _scanner.dispose();
    if (!mounted) return;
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
    final levels = ContentDatabase.instance!.levels;
    final level = levels.maybe(levelId) ?? levels.all.first;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context)
          .push(
        MaterialPageRoute<void>(
          builder: (_) => NetworkedGameScreen(level: level, bridge: session),
        ),
      )
          .then((_) {
        if (mounted) setState(() => _navigated = false);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1B1B2F),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        title: Text(_session == null ? 'JOIN GAME' : 'ROOM LOBBY'),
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
              _connectivityBanner(),
              const SizedBox(height: 16),
              SizedBox(
                height: 64,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orangeAccent,
                    foregroundColor: Colors.black,
                    textStyle: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  onPressed: _connecting ? null : _scan,
                  icon: const Icon(Icons.qr_code_scanner, size: 28),
                  label: const Text('SCAN QR TO JOIN'),
                ),
              ),
              const SizedBox(height: 24),
              const Row(
                children: [
                  Icon(Icons.wifi_find, color: Colors.orangeAccent, size: 20),
                  SizedBox(width: 8),
                  Text('ROOMS NEARBY',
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
                          Text('Looking for rooms...',
                              style: TextStyle(color: Colors.white54)),
                          SizedBox(height: 4),
                          Text('Or scan the host\'s QR code above.',
                              style: TextStyle(
                                  color: Colors.white38, fontSize: 12)),
                        ],
                      ),
                    );
                  }
                  return Column(
                    children: [for (final room in rooms) _roomTile(room)],
                  );
                },
              ),
              const SizedBox(height: 24),
              _manualEntry(),
              if (_error != null) ...[
                const SizedBox(height: 16),
                Text(_error!,
                    textAlign: TextAlign.center,
                    style:
                        const TextStyle(color: Colors.redAccent, fontSize: 13)),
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

  Widget _connectivityBanner() {
    return ValueListenableBuilder<LinkStatus>(
      valueListenable: _connectivity.status,
      builder: (context, status, _) {
        final Color color;
        final IconData icon;
        final String title;
        final String detail;
        if (status.hasWifi) {
          color = const Color(0xFF66BB6A);
          icon = Icons.wifi;
          title = 'WiFi connected';
          detail = 'Finding rooms on this network...';
        } else if (status.hasAny) {
          color = Colors.orangeAccent;
          icon = Icons.wifi_off;
          title = 'Not on WiFi';
          detail = 'Turn on WiFi, or join the host\'s hotspot, then scan.';
        } else {
          color = Colors.orangeAccent;
          icon = Icons.wifi_off;
          title = 'No network';
          detail = 'Turn on WiFi. No WiFi? Use the host\'s hotspot.';
        }
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: 0.5)),
          ),
          child: Row(
            children: [
              Icon(icon, color: color, size: 26),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: TextStyle(
                            color: color,
                            fontWeight: FontWeight.bold,
                            fontSize: 14)),
                    const SizedBox(height: 2),
                    Text(detail,
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 12, height: 1.3)),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _manualEntry() {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(top: 4),
        iconColor: Colors.orangeAccent,
        collapsedIconColor: Colors.white54,
        title: const Text('Can\'t scan? Enter details',
            style: TextStyle(color: Colors.white70, fontSize: 14)),
        children: [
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
                  onSubmitted: (value) {
                    final target = decodeJoinTarget(value);
                    if (target != null) {
                      _join(target.address, port: target.port);
                    }
                  },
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
                      : () {
                          final target =
                              decodeJoinTarget(_addressController.text);
                          if (target != null) {
                            _join(target.address, port: target.port);
                          }
                        },
                  child: const Text('CONNECT'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _roomTile(RoomInfo room) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap:
            room.isFull ? null : () => _join(room.hostAddress, port: room.port),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(16),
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
                  if (state.matchConfig != null)
                    Text(
                        '${state.levelId} · ${state.matchConfig!['difficulty']} · '
                        '${state.count} chefs · Dish targets: '
                        '${(state.matchConfig!['dishTargets'] as List).join(' / ')}',
                        style: const TextStyle(color: Colors.white70)),
                  ValueListenableBuilder<String?>(
                      valueListenable: session.error,
                      builder: (_, error, child) => error == null
                          ? const SizedBox.shrink()
                          : Text(error,
                              style: const TextStyle(color: Colors.redAccent))),
                  SizedBox(
                    height: 56,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor:
                            ready ? Colors.white12 : Colors.orangeAccent,
                        foregroundColor: ready ? Colors.white70 : Colors.black,
                      ),
                      onPressed: () => session.setReady(!ready),
                      icon: Icon(ready ? Icons.check_circle : Icons.thumb_up),
                      label: Text(ready ? 'READY!' : 'I\'M READY',
                          style: const TextStyle(
                              fontSize: 17, fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Waiting for the host to start...',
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
