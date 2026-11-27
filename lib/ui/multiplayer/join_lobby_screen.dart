import 'package:flutter/material.dart';

import '../../game/registry/content_database.dart';
import '../../game/systems/profile_settings_service.dart';
import '../../net/client_session.dart';
import '../../net/connectivity.dart';
import '../../net/discovery.dart';
import '../../net/net_config.dart';
import '../../net/protocol.dart';
import '../components/pixel_nine_slice_button.dart';
import '../generated/shift_buttons.g.dart';
import '../networked_game_screen.dart';
import '../pixel_ui.dart';
import 'lobby_widgets.dart';
import 'multiplayer_shell.dart';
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
  late final TextEditingController _nameController;
  final TextEditingController _addressController = TextEditingController();

  ClientSession? _session;
  bool _connecting = false;
  String? _error;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: ProfileSettingsService.instance.chefName,
    );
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
    final avatarId = ProfileSettingsService.instance.avatar.id;
    final session = ClientSession(
      playerName: name.isEmpty ? 'PLAYER' : name,
      character: kCharacterIds.contains(avatarId) ? avatarId : null,
    );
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
    return MultiplayerShell(
      title: 'JOIN GAME',
      subtitle: _session == null ? 'PARTY ENTRY' : 'ROOM LOBBY',
      child: _session == null ? _browser() : _lobby(_session!),
    );
  }

  Widget _browser() {
    return SingleChildScrollView(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _connectivityBanner(),
              const SizedBox(height: 16),
              Center(
                child: PixelNineSliceButton(
                  label: 'SCAN QR TO JOIN',
                  states: ShiftButtons.byComponentAndState['btn_primary']!,
                  width: 280,
                  height: 54,
                  fontSize: 14,
                  showFocusCorners: true,
                  leadingIcon: const Icon(
                    Icons.qr_code_scanner_rounded,
                    color: Color(0xFF1E1724),
                    size: 20,
                  ),
                  onPressed: _connecting ? null : _scan,
                ),
              ),
              const SizedBox(height: 22),
              const MultiplayerSectionLabel(
                label: 'ROOMS NEARBY',
                icon: Icons.wifi_find_rounded,
              ),
              const SizedBox(height: 12),
              ValueListenableBuilder<List<RoomInfo>>(
                valueListenable: _scanner.rooms,
                builder: (context, rooms, _) {
                  if (rooms.isEmpty) {
                    return const MultiplayerPanel(
                      child: Column(
                        children: [
                          SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: KitchenPalette.butter),
                          ),
                          SizedBox(height: 12),
                          Text('Looking for rooms...',
                              style: TextStyle(
                                  color: KitchenPalette.smoke,
                                  fontFamily: 'monospace',
                                  fontSize: 12)),
                          SizedBox(height: 4),
                          Text('Or scan the host\'s QR code above.',
                              style: TextStyle(
                                  color: KitchenPalette.smoke,
                                  fontFamily: 'monospace',
                                  fontSize: 11)),
                        ],
                      ),
                    );
                  }
                  return Column(
                    children: [for (final room in rooms) _roomTile(room)],
                  );
                },
              ),
              const SizedBox(height: 22),
              _manualEntry(),
              if (_error != null) ...[
                const SizedBox(height: 14),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: KitchenPalette.tomato,
                    fontFamily: 'monospace',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
              if (_connecting) ...[
                const SizedBox(height: 18),
                const Center(
                  child: CircularProgressIndicator(
                      color: KitchenPalette.butter),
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
          color = KitchenPalette.mint;
          icon = Icons.wifi;
          title = 'WiFi connected';
          detail = 'Finding rooms on this network...';
        } else if (status.hasAny) {
          color = KitchenPalette.butter;
          icon = Icons.wifi_off;
          title = 'Not on WiFi';
          detail = 'Turn on WiFi, or join the host\'s hotspot, then scan.';
        } else {
          color = KitchenPalette.butter;
          icon = Icons.wifi_off;
          title = 'No network';
          detail = 'Turn on WiFi. No WiFi? Use the host\'s hotspot.';
        }
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: 0.55), width: 1.5),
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
                            fontFamily: 'monospace',
                            fontWeight: FontWeight.w900,
                            fontSize: 13)),
                    const SizedBox(height: 2),
                    Text(detail,
                        style: const TextStyle(
                            color: KitchenPalette.smoke,
                            fontFamily: 'monospace',
                            fontSize: 11,
                            height: 1.35)),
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
    return MultiplayerPanel(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      accent: KitchenPalette.smoke,
      child: Material(
        type: MaterialType.transparency,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            tilePadding: EdgeInsets.zero,
            childrenPadding: const EdgeInsets.only(top: 4, bottom: 12),
            iconColor: KitchenPalette.butter,
            collapsedIconColor: KitchenPalette.smoke,
            title: const Text('Can\'t scan? Enter details',
                style: TextStyle(
                    color: KitchenPalette.cream,
                    fontFamily: 'monospace',
                    fontSize: 12,
                    fontWeight: FontWeight.w700)),
            children: [
              TextField(
                controller: _nameController,
                maxLength: 16,
                style: const TextStyle(
                    color: KitchenPalette.cream, fontFamily: 'monospace'),
                decoration: const InputDecoration(
                  labelText: 'Your name',
                  counterText: '',
                  labelStyle: TextStyle(color: KitchenPalette.smoke),
                  enabledBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: KitchenPalette.smoke)),
                  focusedBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: KitchenPalette.butter)),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _addressController,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(
                          color: KitchenPalette.cream,
                          fontFamily: 'monospace'),
                      decoration: const InputDecoration(
                        labelText: 'Host address (e.g. 192.168.43.1)',
                        labelStyle: TextStyle(color: KitchenPalette.smoke),
                        enabledBorder: OutlineInputBorder(
                            borderSide:
                                BorderSide(color: KitchenPalette.smoke)),
                        focusedBorder: OutlineInputBorder(
                            borderSide:
                                BorderSide(color: KitchenPalette.butter)),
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
                  PixelNineSliceButton(
                    label: 'CONNECT',
                    states: ShiftButtons.byComponentAndState['btn_primary']!,
                    width: 120,
                    height: 48,
                    fontSize: 12,
                    onPressed: _connecting
                        ? null
                        : () {
                            final target =
                                decodeJoinTarget(_addressController.text);
                            if (target != null) {
                              _join(target.address, port: target.port);
                            }
                          },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _roomTile(RoomInfo room) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Opacity(
        opacity: room.isFull ? 0.55 : 1,
        child: InkWell(
          onTap: room.isFull
              ? null
              : () => _join(room.hostAddress, port: room.port),
          borderRadius: BorderRadius.circular(12),
          child: MultiplayerPanel(
            padding: const EdgeInsets.all(14),
            accent: room.isFull ? KitchenPalette.smoke : KitchenPalette.ember,
            child: Row(
              children: [
                const Icon(Icons.meeting_room_rounded,
                    color: KitchenPalette.butter),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(room.roomName,
                          style: const TextStyle(
                              color: KitchenPalette.cream,
                              fontFamily: 'monospace',
                              fontSize: 14,
                              fontWeight: FontWeight.w800)),
                      Text('${room.hostAddress}:${room.port}',
                          style: const TextStyle(
                              color: KitchenPalette.smoke,
                              fontFamily: 'monospace',
                              fontSize: 11)),
                    ],
                  ),
                ),
                Text('${room.playerCount}/${room.maxPlayers}',
                    style: TextStyle(
                        color: room.isFull
                            ? KitchenPalette.smoke
                            : KitchenPalette.butter,
                        fontFamily: 'monospace',
                        fontWeight: FontWeight.w900)),
              ],
            ),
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
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  MultiplayerPanel(
                    accent: KitchenPalette.butter,
                    child: Row(
                      children: [
                        const Icon(Icons.meeting_room_rounded,
                            color: KitchenPalette.butter),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(state.roomName,
                              style: const TextStyle(
                                  color: KitchenPalette.cream,
                                  fontFamily: 'monospace',
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800)),
                        ),
                        Text('${state.count}/$kMaxPlayers',
                            style: const TextStyle(
                                color: KitchenPalette.butter,
                                fontFamily: 'monospace',
                                fontWeight: FontWeight.w900)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  PlayerSlotGrid(
                    players: state.players,
                    localPlayerId: session.localPlayerId,
                    onToggleReady: session.setReady,
                  ),
                  const SizedBox(height: 20),
                  if (state.matchConfig != null)
                    Text(
                      '${state.levelId} · ${state.matchConfig!['difficulty']} · '
                      '${state.count} chefs · Dish targets: '
                      '${(state.matchConfig!['dishTargets'] as List).join(' / ')}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          color: KitchenPalette.smoke,
                          fontFamily: 'monospace',
                          fontSize: 11,
                          fontWeight: FontWeight.w700),
                    ),
                  ValueListenableBuilder<String?>(
                      valueListenable: session.error,
                      builder: (_, error, child) => error == null
                          ? const SizedBox.shrink()
                          : Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: Text(error,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                      color: KitchenPalette.tomato,
                                      fontFamily: 'monospace',
                                      fontSize: 12)),
                            )),
                  const SizedBox(height: 16),
                  Center(
                    child: PixelNineSliceButton(
                      label: ready ? 'READY!' : 'I\'M READY',
                      states: ShiftButtons.byComponentAndState[
                          ready ? 'btn_secondary' : 'btn_primary']!,
                      width: 200,
                      height: 48,
                      fontSize: 13.5,
                      showFocusCorners: !ready,
                      leadingIcon: Icon(
                        ready ? Icons.check_circle : Icons.thumb_up,
                        color: const Color(0xFF1E1724),
                        size: 18,
                      ),
                      onPressed: () => session.setReady(!ready),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Waiting for the host to start...',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: KitchenPalette.smoke,
                        fontFamily: 'monospace',
                        fontSize: 11),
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
