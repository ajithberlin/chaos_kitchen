import 'package:flutter/material.dart';

import '../../game/systems/profile_settings_service.dart';
import '../components/pixel_icons.dart';

/// Game profile modal dialog.
class ProfileDialog extends StatefulWidget {
  const ProfileDialog({super.key});

  @override
  State<ProfileDialog> createState() => _ProfileDialogState();
}

class _ProfileDialogState extends State<ProfileDialog> {
  late final TextEditingController _nameController;
  bool _isEditingName = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: ProfileSettingsService.instance.chefName,
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _saveName() {
    ProfileSettingsService.instance.setChefName(_nameController.text);
    setState(() => _isEditingName = false);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: AnimatedBuilder(
        animation: ProfileSettingsService.instance,
        builder: (context, _) {
          final profile = ProfileSettingsService.instance;

          return Container(
            width: 580,
            constraints: const BoxConstraints(maxHeight: 560),
            decoration: BoxDecoration(
              color: const Color(0xFF100f24),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: const Color(0xFFffce57),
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
                    padding: const EdgeInsets.fromLTRB(24, 18, 24, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildChefCard(profile),
                        const SizedBox(height: 20),
                        _buildSectionHeader('SELECT CHEF MASCOT'),
                        const SizedBox(height: 12),
                        _buildAvatarSelector(profile),
                        const SizedBox(height: 20),
                        _buildSectionHeader('CAREER STATS'),
                        const SizedBox(height: 12),
                        _buildCareerStats(profile),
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
          const PixelChefHatIcon(size: 22, color: Color(0xFFffce57)),
          const SizedBox(width: 10),
          const Text(
            'CHEF PROFILE',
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
            icon: const Icon(Icons.close_rounded,
                color: Color(0xFFb2cfcf), size: 22),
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

  Widget _buildChefCard(ProfileSettingsService profile) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF242A42), Color(0xFF162536)],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF427d79), width: 1.5),
      ),
      child: Row(
        children: [
          // Large Avatar Preview
          Container(
            width: 70,
            height: 70,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFffce57), width: 2.5),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFffce57).withValues(alpha: 0.3),
                  blurRadius: 10,
                  spreadRadius: 1,
                ),
              ],
            ),
            child: ClipOval(
              child: PixelAvatarWidget(
                avatarId: profile.avatar.id,
                size: 70,
                showBorder: false,
              ),
            ),
          ),
          const SizedBox(width: 18),
          // Chef Details
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (!_isEditingName) ...[
                      Text(
                        profile.chefName,
                        style: const TextStyle(
                          color: Color(0xFFFFF1D0),
                          fontFamily: 'monospace',
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.edit_rounded,
                            size: 16, color: Color(0xFFffce57)),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        constraints: const BoxConstraints(),
                        tooltip: 'Edit Name',
                        onPressed: () => setState(() => _isEditingName = true),
                      ),
                    ] else ...[
                      Expanded(
                        child: TextField(
                          controller: _nameController,
                          autofocus: true,
                          style: const TextStyle(
                            color: Color(0xFFFFF1D0),
                            fontFamily: 'monospace',
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                          ),
                          decoration: const InputDecoration(
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            focusedBorder: UnderlineInputBorder(
                              borderSide: BorderSide(
                                  color: Color(0xFFffce57), width: 2),
                            ),
                          ),
                          onSubmitted: (_) => _saveName(),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.check_rounded,
                            size: 20, color: Color(0xFF41d6a3)),
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        constraints: const BoxConstraints(),
                        onPressed: _saveName,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  profile.chefTitle,
                  style: const TextStyle(
                    color: Color(0xFF41d6a3),
                    fontFamily: 'monospace',
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                  ),
                ),
                const SizedBox(height: 10),
                // XP Progress Bar
                Row(
                  children: [
                    Text(
                      'Lv. ${profile.level}',
                      style: const TextStyle(
                        color: Color(0xFFffce57),
                        fontFamily: 'monospace',
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value:
                              profile.levelProgressXp / profile.levelRequiredXp,
                          minHeight: 8,
                          backgroundColor: const Color(0xFF131522),
                          valueColor: const AlwaysStoppedAnimation<Color>(
                              Color(0xFFffce57)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${profile.levelProgressXp}/${profile.levelRequiredXp} XP',
                      style: const TextStyle(
                        color: Color(0xFFb2cfcf),
                        fontFamily: 'monospace',
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAvatarSelector(ProfileSettingsService profile) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: ChefAvatar.values.map((avatar) {
        final isSelected = profile.avatar == avatar;

        return GestureDetector(
          onTap: () => profile.setAvatar(avatar),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            width: 96,
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            decoration: BoxDecoration(
              color: isSelected
                  ? const Color(0xFF2C3452)
                  : const Color(0xFF17313c),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isSelected
                    ? const Color(0xFFffce57)
                    : const Color(0xFF22625b),
                width: isSelected ? 2.0 : 1.0,
              ),
              boxShadow: [
                if (isSelected)
                  BoxShadow(
                    color: const Color(0xFFffce57).withValues(alpha: 0.35),
                    blurRadius: 10,
                    spreadRadius: 1,
                  ),
              ],
            ),
            child: Column(
              children: [
                PixelAvatarWidget(
                  avatarId: avatar.id,
                  size: 44,
                  showBorder: isSelected,
                ),
                const SizedBox(height: 8),
                Text(
                  avatar.displayName,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isSelected
                        ? const Color(0xFFFFF1D0)
                        : const Color(0xFFb2cfcf),
                    fontFamily: 'monospace',
                    fontSize: 9,
                    fontWeight: isSelected ? FontWeight.w900 : FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildCareerStats(ProfileSettingsService profile) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF17313c),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF245358)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _StatColumn(
            icon: const PixelCoinIcon(size: 20),
            value: '${profile.coins}',
            label: 'COINS',
          ),
          Container(width: 1, height: 32, color: const Color(0xFF245358)),
          const _StatColumn(
            icon: Icon(Icons.star_rounded, color: Color(0xFFFBBF24), size: 22),
            value: '0 / 21',
            label: 'STARS',
          ),
          Container(width: 1, height: 32, color: const Color(0xFF245358)),
          _StatColumn(
            icon: const Icon(Icons.restaurant_rounded,
                color: Color(0xFF41d6a3), size: 20),
            value: '${profile.shiftsCompleted}',
            label: 'SHIFTS',
          ),
          Container(width: 1, height: 32, color: const Color(0xFF245358)),
          _StatColumn(
            icon: const Icon(Icons.emoji_events_rounded,
                color: Color(0xFF49e2b5), size: 20),
            value: '${profile.highScore}',
            label: 'BEST SCORE',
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
          const Expanded(
            child: Text(
              'Keep cooking to earn stars & coins!',
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Color(0xFF6B7280),
                fontFamily: 'monospace',
                fontSize: 10,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              if (_isEditingName) _saveName();
              Navigator.of(context).pop();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFffce57),
              foregroundColor: const Color(0xFF100f24),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
            ),
            child: const Text(
              'SAVE & CLOSE',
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

class _StatColumn extends StatelessWidget {
  const _StatColumn({
    required this.icon,
    required this.value,
    required this.label,
  });

  final Widget icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        icon,
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: Color(0xFFFFF1D0),
            fontFamily: 'monospace',
            fontSize: 13,
            fontWeight: FontWeight.w900,
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFFb2cfcf),
            fontFamily: 'monospace',
            fontSize: 8.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}
