import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Editorial book cover widget using bundled Blue & White illustrations,
/// a subtle book-spine crease, and a crisp bottom scrim for legible titles.
class BookCoverArt extends StatelessWidget {
  static const List<String> coverAssets = [
    'assets/images/cover_ocean_wave.jpg',
    'assets/images/cover_tech_mind.jpg',
    'assets/images/cover_night_calm.jpg',
  ];

  static const String emptyIllustrationAsset =
      'assets/images/empty_library.jpg';

  final String seed;
  final String? badgeText;
  final String? title;
  final Widget? topRightAction;
  final BorderRadius borderRadius;

  const BookCoverArt({
    super.key,
    required this.seed,
    this.badgeText,
    this.title,
    this.topRightAction,
    this.borderRadius = const BorderRadius.all(Radius.circular(14)),
  });

  static String assetForSeed(String seed) {
    final hash = seed.codeUnits.fold<int>(0, (a, b) => a + b);
    return coverAssets[hash % coverAssets.length];
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: borderRadius,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Illustrated cover image
          Image.asset(
            assetForSeed(seed),
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Container(
              decoration: BoxDecoration(
                gradient: AppTheme.bookCoverGradient(seed),
              ),
            ),
          ),

          // Soft dark-navy gradient scrim for legibility
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  const Color(0xFF0A244D).withValues(alpha: 0.25),
                  Colors.transparent,
                  const Color(0xFF0A244D).withValues(alpha: 0.78),
                ],
                stops: const [0.0, 0.42, 1.0],
              ),
            ),
          ),

          // Book-spine highlight & crease along left edge
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: 10,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.black.withValues(alpha: 0.28),
                    Colors.white.withValues(alpha: 0.22),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          // Foreground content (badge, menu, title)
          Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    if (badgeText != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.90),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          badgeText!,
                          style: const TextStyle(
                            color: AppTheme.deepNavy,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.3,
                          ),
                        ),
                      )
                    else
                      const SizedBox.shrink(),
                    if (topRightAction != null) topRightAction!,
                  ],
                ),
                const Spacer(),
                if (title != null)
                  Text(
                    title!,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      height: 1.25,
                      shadows: [
                        Shadow(
                          color: Colors.black45,
                          blurRadius: 6,
                          offset: Offset(0, 1),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class EmptyStateIllustration extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget? action;

  const EmptyStateIllustration({
    super.key,
    required this.title,
    required this.subtitle,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 170,
              height: 170,
              decoration: BoxDecoration(
                color: AppTheme.pureWhite,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: AppTheme.cardBorder),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.primaryBlue.withValues(alpha: 0.08),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(27),
                child: Image.asset(
                  BookCoverArt.emptyIllustrationAsset,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13.5,
                height: 1.45,
                color: AppTheme.textSecondary,
              ),
            ),
            if (action != null) ...[
              const SizedBox(height: 18),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}
