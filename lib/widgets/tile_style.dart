import 'package:flutter/material.dart';

/// Accent colors for folder and quiz tiles. Tiles without a cover image use a
/// neutral surface, so these only show up as an icon and the fill of
/// an active toggle. Mid-tone so they read on light and dark surfaces alike.
const kTileAccents = [
  Color(0xFF5C6BC0), // indigo
  Color(0xFF26A69A), // teal
  Color(0xFFE57368), // coral
  Color(0xFF9C6ADE), // plum
  Color(0xFFD4A23A), // amber
  Color(0xFF7CA35A), // moss
  Color(0xFFD96C9A), // rose
  Color(0xFF5B8DB8), // steel
];

/// Picks a stable accent for [title]. A polynomial hash rather than a plain
/// sum of code units, so anagrams and near-identical titles spread out.
/// Quizzes pass an [offset] so a quiz and a folder with the same name differ.
Color tileAccentFor(String title, {int offset = 0}) {
  var hash = 0;
  for (final unit in title.codeUnits) {
    hash = (hash * 31 + unit) & 0x7fffffff;
  }
  return kTileAccents[(hash + offset) % kTileAccents.length];
}

/// Neutral drop shadow shared by the tiles.
BoxShadow tileShadow({required bool hovering}) => BoxShadow(
      color: Colors.black.withValues(alpha: hovering ? 0.16 : 0.08),
      blurRadius: hovering ? 14 : 8,
      offset: const Offset(0, 3),
    );

/// Round toggle used on tiles (SRS, favorite, play). The state is carried by
/// the fill, not by the icon's hue, so it stays readable on every accent and
/// on any cover image: active is a solid chip, inactive is a faint one.
class TileToggleChip extends StatelessWidget {
  final IconData icon;
  final bool active;
  final Color activeColor;

  /// Whether the chip sits on a cover image (dark gradient) rather than the
  /// neutral surface.
  final bool onImage;

  /// Marks a partly enabled state (a folder with only some quizzes enrolled).
  final bool mixed;
  final VoidCallback? onTap;
  final double size;

  const TileToggleChip({
    super.key,
    required this.icon,
    required this.active,
    required this.activeColor,
    required this.onImage,
    required this.onTap,
    this.mixed = false,
    this.size = 16,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    final Color fill;
    final Color iconColor;
    if (active) {
      fill = onImage ? Colors.white : activeColor;
      iconColor = onImage ? activeColor : Colors.white;
    } else {
      fill = onImage ? Colors.black45 : Colors.transparent;
      iconColor = onImage
          ? Colors.white60
          : scheme.onSurfaceVariant.withValues(alpha: 0.6);
    }

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        // Widens the hit area without growing the visible chip.
        padding: const EdgeInsets.all(3),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: fill,
            shape: BoxShape.circle,
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Icon(icon, color: iconColor, size: size),
              if (mixed)
                Positioned(
                  top: -7,
                  right: -7,
                  child: Text(
                    '*',
                    style: TextStyle(
                      color: onImage || active ? Colors.white : activeColor,
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      height: 1,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Small pill with an optional icon, used for counts and language tags.
class TileBadge extends StatelessWidget {
  final IconData? icon;
  final String label;
  final bool onImage;

  const TileBadge({
    super.key,
    this.icon,
    required this.label,
    required this.onImage,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final foreground = onImage ? Colors.white70 : scheme.onSurfaceVariant;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: onImage ? Colors.black38 : scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, color: foreground, size: 11),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                color: foreground,
                fontSize: 10,
                fontWeight: FontWeight.w500,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
