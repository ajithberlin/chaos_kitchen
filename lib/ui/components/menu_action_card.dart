import 'package:flutter/material.dart';

/// Primary action button for the Title Screen (e.g. "START SHIFT" and "MULTIPLAYER").
class PrimaryHeroButton extends StatefulWidget {
  const PrimaryHeroButton({
    super.key,
    required this.label,
    required this.onPressed,
    required this.icon,
    this.primary = true,
    this.width = 340,
    this.height = 68,
    this.semanticsLabel,
  });

  final String label;
  final VoidCallback onPressed;
  final Widget icon;
  final bool primary;
  final double width;
  final double height;
  final String? semanticsLabel;

  @override
  State<PrimaryHeroButton> createState() => _PrimaryHeroButtonState();
}

class _PrimaryHeroButtonState extends State<PrimaryHeroButton> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    // Primary: Golden amber/warm yellow. Secondary: Dark slate navy.
    final gradient = widget.primary
        ? const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFFFFC93E),
              Color(0xFFF59E0B),
            ],
          )
        : const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF282E47),
              Color(0xFF1E2235),
            ],
          );

    final borderColor = widget.primary
        ? (_hovered ? const Color(0xFFFFE082) : const Color(0xFFD97706))
        : (_hovered ? const Color(0xFF6B7BA8) : const Color(0xFF414A6E));

    final textColor = widget.primary
        ? const Color(0xFF1E1B2E)
        : const Color(0xFFF3F4F8);

    final chevronColor = widget.primary
        ? const Color(0xFF1E1B2E)
        : const Color(0xFFB0B7D1);

    return Semantics(
      label: widget.semanticsLabel ?? widget.label,
      button: true,
      container: true,
      excludeSemantics: widget.semanticsLabel != null,
      child: MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onPressed,
        child: AnimatedScale(
          scale: _pressed ? 0.98 : (_hovered ? 1.02 : 1.0),
          duration: const Duration(milliseconds: 100),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: widget.width,
            height: widget.height,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            decoration: BoxDecoration(
              gradient: gradient,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderColor, width: 2),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.45),
                  offset: const Offset(0, 4),
                  blurRadius: 6,
                ),
                if (_hovered)
                  BoxShadow(
                    color: (widget.primary
                            ? const Color(0xFFF59E0B)
                            : const Color(0xFF5B6994))
                        .withValues(alpha: 0.35),
                    blurRadius: 16,
                    spreadRadius: 2,
                  ),
              ],
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 32,
                  height: 32,
                  child: Center(child: widget.icon),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    widget.label,
                    style: TextStyle(
                      color: textColor,
                      fontFamily: 'monospace',
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2.0,
                    ),
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: chevronColor,
                  size: 26,
                ),
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }
}

/// Rectangular choice card for multiplayer lobby (e.g. HOST GAME & JOIN GAME).
class ChoiceCard extends StatefulWidget {
  const ChoiceCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    required this.primaryColor,
    required this.accentColor,
    required this.iconBgColor,
    this.compact = false,
  });

  final Widget icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Color primaryColor;
  final Color accentColor;
  final Color iconBgColor;
  final bool compact;

  @override
  State<ChoiceCard> createState() => _ChoiceCardState();
}

class _ChoiceCardState extends State<ChoiceCard> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _pressed ? 0.98 : (_hovered ? 1.02 : 1.0),
          duration: const Duration(milliseconds: 100),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            padding: EdgeInsets.symmetric(
              horizontal: widget.compact ? 14 : 18,
              vertical: widget.compact ? 12 : 16,
            ),
            decoration: BoxDecoration(
              color: widget.primaryColor.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _hovered
                    ? widget.accentColor
                    : widget.accentColor.withValues(alpha: 0.65),
                width: 2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.45),
                  offset: const Offset(0, 4),
                  blurRadius: 6,
                ),
                if (_hovered)
                  BoxShadow(
                    color: widget.accentColor.withValues(alpha: 0.35),
                    blurRadius: 14,
                    spreadRadius: 1,
                  ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: widget.compact ? 44 : 52,
                  height: widget.compact ? 44 : 52,
                  decoration: BoxDecoration(
                    color: widget.iconBgColor,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: widget.accentColor.withValues(alpha: 0.4),
                      width: 1.5,
                    ),
                  ),
                  child: Center(child: widget.icon),
                ),
                SizedBox(width: widget.compact ? 12 : 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.title,
                        style: TextStyle(
                          color: const Color(0xFFFFF1D0),
                          fontFamily: 'monospace',
                          fontSize: widget.compact ? 14 : 16,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.6,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        widget.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: const Color(0xFFD1D5DB).withValues(alpha: 0.85),
                          fontFamily: 'monospace',
                          fontSize: widget.compact ? 10 : 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.chevron_right_rounded,
                  color: widget.accentColor,
                  size: widget.compact ? 22 : 26,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Horizontal information bar (e.g. "How it works").
class InfoCard extends StatefulWidget {
  const InfoCard({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    this.onTap,
    this.compact = false,
  });

  final Widget icon;
  final String title;
  final String description;
  final VoidCallback? onTap;
  final bool compact;

  @override
  State<InfoCard> createState() => _InfoCardState();
}

class _InfoCardState extends State<InfoCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: widget.onTap != null ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: EdgeInsets.symmetric(
            horizontal: widget.compact ? 14 : 18,
            vertical: widget.compact ? 10 : 14,
          ),
          decoration: BoxDecoration(
            color: const Color(0xFF1E2235).withValues(alpha: 0.88),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: _hovered
                  ? const Color(0xFF5B6A99)
                  : const Color(0xFF373E5B),
              width: 1.5,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x66000000),
                offset: Offset(0, 3),
                blurRadius: 4,
              ),
            ],
          ),
          child: Row(
            children: [
              SizedBox(
                width: widget.compact ? 24 : 28,
                height: widget.compact ? 24 : 28,
                child: Center(child: widget.icon),
              ),
              SizedBox(width: widget.compact ? 12 : 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.title,
                      style: TextStyle(
                        color: const Color(0xFFFFF1D0),
                        fontFamily: 'monospace',
                        fontSize: widget.compact ? 11 : 12,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: const Color(0xFF9C9AB4),
                        fontFamily: 'monospace',
                        fontSize: widget.compact ? 9.5 : 11,
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.onTap != null)
                const Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFF6B769E),
                  size: 20,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Small compact chip for "How it works" that triggers the popover dialog.
class HowItWorksChip extends StatefulWidget {
  const HowItWorksChip({
    super.key,
    required this.onTap,
  });

  final VoidCallback onTap;

  @override
  State<HowItWorksChip> createState() => _HowItWorksChipState();
}

class _HowItWorksChipState extends State<HowItWorksChip> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: const Color(0xFF1E2235).withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: _hovered
                  ? const Color(0xFFF9C74F)
                  : const Color(0xFF454E70),
              width: 1.5,
            ),
            boxShadow: [
              if (_hovered)
                BoxShadow(
                  color: const Color(0xFFF9C74F).withValues(alpha: 0.25),
                  blurRadius: 8,
                  spreadRadius: 1,
                ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.lightbulb_outline_rounded,
                color: Color(0xFFF9C74F),
                size: 15,
              ),
              const SizedBox(width: 6),
              const Text(
                'How it works',
                style: TextStyle(
                  color: Color(0xFFFFF1D0),
                  fontFamily: 'monospace',
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right_rounded,
                color: _hovered ? const Color(0xFFF9C74F) : const Color(0xFF8B92AB),
                size: 16,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

