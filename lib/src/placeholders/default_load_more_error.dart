import 'package:flutter/material.dart';

/// The default widget shown at the end of the list when loading the *next*
/// page fails (items are already on screen).
///
/// Displays a compact message with a retry button, so the user can recover
/// without losing the items already loaded.
///
/// You can replace this with any widget via the [errorMoreIndicator]
/// parameter on [MoInfiniteScroll] or [MoInfiniteScrollSliver].
class DefaultLoadMoreError extends StatelessWidget {
  /// Creates a [DefaultLoadMoreError].
  ///
  /// [onRetry] is called when the user taps the retry button.
  const DefaultLoadMoreError({
    super.key,
    required this.onRetry,
    this.message = 'Could not load more',
  });

  /// Called when the user taps the retry button.
  final VoidCallback onRetry;

  /// The message displayed next to the retry button.
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        children: [
          Text(
            message,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}
