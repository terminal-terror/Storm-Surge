import 'package:flutter/material.dart';

/// Small, reusable avatar widget.
///
/// - If [imageUrl] is non-empty, shows it as a circular network image.
/// - Otherwise falls back to a tinted circle with [fallbackText] (usually an initial).
class AppAvatar extends StatelessWidget {
  final String? imageUrl;
  final double radius;
  final String fallbackText;

  const AppAvatar({
    super.key,
    required this.radius,
    required this.fallbackText,
    this.imageUrl,
  });

  @override
  Widget build(BuildContext context) {
    final url = (imageUrl ?? '').trim();
    final hasUrl = url.isNotEmpty;

    // Keep the same general look across the app.
    final bg = Theme.of(context).colorScheme.primary.withValues(alpha: 0.12);

    return CircleAvatar(
      radius: radius,
      backgroundColor: hasUrl ? Colors.transparent : bg,
      backgroundImage: hasUrl ? NetworkImage(url) : null,
      onBackgroundImageError: hasUrl ? (_, _) {} : null,
      child: hasUrl
          ? null
          : Text(
              fallbackText.isNotEmpty ? fallbackText : '?',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: radius * 0.9,
              ),
            ),
    );
  }
}
