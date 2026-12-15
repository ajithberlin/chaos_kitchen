import 'package:flutter/material.dart';

import '../../game/systems/profile_settings_service.dart';
import '../../game/systems/match_balance.dart';
import '../../game_brand.dart';
import '../components/pixel_icons.dart';
import '../pixel_ui.dart';

/// Game settings modal dialog.
class SettingsDialog extends StatefulWidget {
  const SettingsDialog({super.key});

  @override
  State<SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<SettingsDialog> {
  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: AnimatedBuilder(
        animation: ProfileSettingsService.instance,
        builder: (context, _) {
          final settings = ProfileSettingsService.instance;

          return Container(
            width: 580,
            constraints: const BoxConstraints(maxHeight: 560),
            decoration: BoxDecoration(
              color: const Color(0xFF100f24),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: const Color(0xFFD97706),
                width: 2.5,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0xCC000000),
                  offset: Offset(0, 10),
                  blurRadius: 20,
                  spreadRadius: 4,
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildHeader(context),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildSectionHeader('AUDIO & SOUND'),
                        const SizedBox(height: 12),
                        _buildMuteToggle(settings),
                        const SizedBox(height: 12),
                        _buildSliderRow(
                          icon: Icons.music_note_rounded,
                          label: 'BGM Music',
                          value: settings.bgmVolume,
                          enabled: !settings.muted,
                          onChanged: (val) => settings.setBgmVolume(val),
                        ),
                        const SizedBox(height: 12),
                        _buildSliderRow(
                          icon: Icons.volume_up_rounded,
                          label: 'Sound Effects (SFX)',
                          value: settings.sfxVolume,
                          enabled: !settings.muted,
                          onChanged: (val) {
                            settings.setSfxVolume(val);
                            settings.previewSfx();
                          },
                        ),
                        const SizedBox(height: 20),
                        _buildSectionHeader('GAMEPLAY & DISPLAY'),
                        const SizedBox(height: 12),
                        const Text('Difficulty', style: TextStyle(color: Color(0xFFFFF1D0), fontWeight: FontWeight.bold)),
                        DropdownButton<GameDifficulty>(
                          key: const ValueKey('difficulty-setting'),
                          value: settings.difficulty,
                          isExpanded: true,
                          dropdownColor: const Color(0xFF17373e),
                          items: [for (final d in GameDifficulty.values)
                            DropdownMenuItem(value: d, child: Text(d.label))],
                          onChanged: (value) { if (value != null) settings.setDifficulty(value); },
                        ),
                        const Text('Applies to all levels and rooms you host. Changes apply to the next shift.',
                          style: TextStyle(color: Color(0xFFb2cfcf), fontSize: 12)),
                        const SizedBox(height: 12),
                        _buildSwitchRow(
                          icon: Icons.vibration_rounded,
                          label: 'Screen Shake',
                          subtitle: 'Camera shake on alarms and burning food',
                          value: settings.screenShake,
                          onChanged: (val) => settings.setScreenShake(val),
                        ),
                        const SizedBox(height: 12),
                        _buildTouchModeRow(settings),
                        const SizedBox(height: 20),
                        _buildControlsSection(context),
                        const SizedBox(height: 24),
                        _buildDangerZone(context, settings),
                      ],
                    ),
                  ),
                ),
                _buildFooter(context),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: const BoxDecoration(
        color: Color(0xFF17373e),
        borderRadius: BorderRadius.vertical(top: Radius.circular(13)),
        border: Border(
          bottom: BorderSide(color: Color(0xFF29605e), width: 1.5),
        ),
      ),
      child: Row(
        children: [
          const PixelGearIcon(size: 20, color: Color(0xFFffce57)),
          const SizedBox(width: 10),
          const Text(
            'SETTINGS',
            style: TextStyle(
              color: Color(0xFFFFF1D0),
              fontFamily: 'monospace',
              fontSize: 16,
              fontWeight: FontWeight.w900,
              letterSpacing: 2.0,
            ),
          ),
          const Spacer(),
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded, color: Color(0xFFb2cfcf), size: 22),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            tooltip: 'Close',
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 12,
          decoration: BoxDecoration(
            color: const Color(0xFFffce57),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            color: Color(0xFFffce57),
            fontFamily: 'monospace',
            fontSize: 11,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.5,
          ),
        ),
      ],
    );
  }

  Widget _buildMuteToggle(ProfileSettingsService settings) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF17313c),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF245358)),
      ),
      child: Row(
        children: [
          Icon(
            settings.muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
            color: settings.muted ? const Color(0xFFEF4444) : const Color(0xFF41d6a3),
            size: 22,
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Master Mute',
              style: TextStyle(
                color: Color(0xFFFFF1D0),
                fontFamily: 'monospace',
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Switch(
            value: settings.muted,
            onChanged: (val) => settings.setMuted(val),
            activeThumbColor: const Color(0xFFEF4444),
            activeTrackColor: const Color(0x66EF4444),
          ),
        ],
      ),
    );
  }

  Widget _buildSliderRow({
    required IconData icon,
    required String label,
    required double value,
    required bool enabled,
    required ValueChanged<double> onChanged,
  }) {
    final pct = (value * 100).toInt();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF17313c),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF245358)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: enabled ? const Color(0xFFffce57) : const Color(0xFF6B7280), size: 18),
              const SizedBox(width: 10),
              Text(
                label,
                style: TextStyle(
                  color: enabled ? const Color(0xFFFFF1D0) : const Color(0xFF6B7280),
                  fontFamily: 'monospace',
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Spacer(),
              Text(
                '$pct%',
                style: TextStyle(
                  color: enabled ? const Color(0xFFffce57) : const Color(0xFF6B7280),
                  fontFamily: 'monospace',
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SliderTheme(
            data: const SliderThemeData(
              trackHeight: 6,
              activeTrackColor: Color(0xFFffce57),
              inactiveTrackColor: Color(0xFF323852),
              thumbColor: Color(0xFFFBBF24),
              thumbShape: RoundSliderThumbShape(enabledThumbRadius: 8),
              overlayShape: RoundSliderOverlayShape(overlayRadius: 16),
            ),
            child: Slider(
              value: value,
              min: 0.0,
              max: 1.0,
              onChanged: enabled ? onChanged : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSwitchRow({
    required IconData icon,
    required String label,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF17313c),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF245358)),
      ),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFFffce57), size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: Color(0xFFFFF1D0),
                    fontFamily: 'monospace',
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: Color(0xFFb2cfcf),
                    fontFamily: 'monospace',
                    fontSize: 9.5,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: const Color(0xFF41d6a3),
            activeTrackColor: const Color(0x6641d6a3),
          ),
        ],
      ),
    );
  }

  Widget _buildTouchModeRow(ProfileSettingsService settings) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF17313c),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF245358)),
      ),
      child: Row(
        children: [
          const Icon(Icons.touch_app_rounded, color: Color(0xFFffce57), size: 20),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Virtual Touch Controls',
              style: TextStyle(
                color: Color(0xFFFFF1D0),
                fontFamily: 'monospace',
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          DropdownButton<String>(
            value: settings.touchControls,
            dropdownColor: const Color(0xFF102e36),
            underline: const SizedBox.shrink(),
            style: const TextStyle(
              color: Color(0xFFffce57),
              fontFamily: 'monospace',
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
            items: const [
              DropdownMenuItem(value: 'auto', child: Text('Auto (Mobile)')),
              DropdownMenuItem(value: 'always', child: Text('Always On')),
              DropdownMenuItem(value: 'off', child: Text('Always Off')),
            ],
            onChanged: (val) {
              if (val != null) settings.setTouchControls(val);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildControlsSection(BuildContext context) {
    final isMobile = isMobileView(context);

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionHeader('TOUCH CONTROLS GUIDE'),
          const SizedBox(height: 10),
          _buildTouchControlsSummary(),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader('KEYBOARD CONTROLS'),
        const SizedBox(height: 10),
        _buildControlsSummary(),
      ],
    );
  }

  Widget _buildTouchControlsSummary() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF121422),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF282F45)),
      ),
      child: const Column(
        children: [
          _TouchGuideRow(
            icon: Icons.sports_esports_rounded,
            title: 'VIRTUAL JOYSTICK',
            desc: 'Drag on left screen to steer chef',
            accentColor: Color(0xFF41d6a3),
          ),
          SizedBox(height: 8),
          _TouchGuideRow(
            icon: Icons.restaurant_rounded,
            title: 'ACTION BUTTON',
            desc: 'Tap right button to chop, wash, cook & plate',
            accentColor: Color(0xFFffce57),
          ),
          SizedBox(height: 8),
          _TouchGuideRow(
            icon: Icons.bolt_rounded,
            title: 'SPRINT / DASH',
            desc: 'Hold or tap dash button for speed burst',
            accentColor: Color(0xFF38B6FF),
          ),
          SizedBox(height: 8),
          _TouchGuideRow(
            icon: Icons.pause_circle_outline_rounded,
            title: 'PAUSE MENU',
            desc: 'Tap pause icon at top to pause shift & open menu',
            accentColor: Color(0xFFE76F51),
          ),
        ],
      ),
    );
  }

  Widget _buildControlsSummary() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF121422),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF282F45)),
      ),
      child: const Column(
        children: [
          _ControlGuideRow(keycap: 'W A S D', desc: 'Move along tile edges (W ↗, D ↘, S ↙, A ↖)'),
          SizedBox(height: 6),
          _ControlGuideRow(keycap: 'SPACE', desc: 'Interact / Chop / Wash / Put down'),
          SizedBox(height: 6),
          _ControlGuideRow(keycap: 'SHIFT', desc: 'Sprint / Dash burst'),
          SizedBox(height: 6),
          _ControlGuideRow(keycap: 'ESC', desc: 'Pause shift / Open menu'),
        ],
      ),
    );
  }

  Widget _buildDangerZone(BuildContext context, ProfileSettingsService settings) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF2C1518),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded, color: Color(0xFFEF4444), size: 20),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Reset All Game Progress',
              style: TextStyle(
                color: Color(0xFFFFD1D1),
                fontFamily: 'monospace',
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          OutlinedButton(
            onPressed: () {
              showDialog<void>(
                context: context,
                builder: (_) => AlertDialog(
                  backgroundColor: const Color(0xFF1E1B2E),
                  title: const Text('Reset Progress?', style: TextStyle(color: Colors.white)),
                  content: const Text(
                    'This will reset your coins, level, and stats back to zero.',
                    style: TextStyle(color: Colors.white70),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
                      onPressed: () {
                        settings.resetAllProgress();
                        Navigator.of(context).pop();
                      },
                      child: const Text('Reset', style: TextStyle(color: Colors.white)),
                    ),
                  ],
                ),
              );
            },
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Color(0xFFEF4444)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            ),
            child: const Text(
              'RESET',
              style: TextStyle(
                color: Color(0xFFEF4444),
                fontFamily: 'monospace',
                fontSize: 10,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFooter(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: const BoxDecoration(
        color: Color(0xFF102e36),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(13)),
        border: Border(
          top: BorderSide(color: Color(0xFF29605e), width: 1.5),
        ),
      ),
      child: Row(
        children: [
          const Text(
            '${GameBrand.title} v1.0.0',
            style: TextStyle(
              color: Color(0xFF6B7280),
              fontFamily: 'monospace',
              fontSize: 10,
            ),
          ),
          const Spacer(),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFffce57),
              foregroundColor: const Color(0xFF100f24),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
            ),
            child: const Text(
              'DONE',
              style: TextStyle(
                fontFamily: 'monospace',
                fontWeight: FontWeight.w900,
                letterSpacing: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ControlGuideRow extends StatelessWidget {
  const _ControlGuideRow({required this.keycap, required this.desc});

  final String keycap;
  final String desc;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        PixelKeycap(label: keycap, fontSize: 8.5),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            desc,
            style: const TextStyle(
              color: Color(0xFFCBD5E1),
              fontFamily: 'monospace',
              fontSize: 10,
            ),
          ),
        ),
      ],
    );
  }
}

class _TouchGuideRow extends StatelessWidget {
  const _TouchGuideRow({
    required this.icon,
    required this.title,
    required this.desc,
    required this.accentColor,
  });

  final IconData icon;
  final String title;
  final String desc;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: accentColor.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: accentColor.withValues(alpha: 0.5),
              width: 1.2,
            ),
          ),
          child: Center(
            child: Icon(icon, color: accentColor, size: 17),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: accentColor,
                  fontFamily: 'monospace',
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                desc,
                style: const TextStyle(
                  color: Color(0xFFCBD5E1),
                  fontFamily: 'monospace',
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
