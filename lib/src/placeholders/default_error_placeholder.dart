import 'package:flutter/material.dart';

/// The default widget shown when the first page fails to load.
///
/// Displays a centred column with an error icon, a message, and an optional
/// retry button.
///
/// You can replace this with any widget via the [errorPlaceholder] parameter
/// on [MoInfiniteScroll] or [MoInfiniteScrollSliver].
class DefaultErrorPlaceholder extends StatelessWidget {
  /// Creates a [DefaultErrorPlaceholder].
  ///
  /// [onRetry] is called when the user taps the retry button. If null, the
  /// button is not shown.
  const DefaultErrorPlaceholder({
    super.key,
    this.onRetry,
    this.message = 'Something went wrong',
  });

  /// Called when the user taps the retry button.
  final VoidCallback? onRetry;

  /// The message displayed below the error icon.
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.error_outline,
            size: 64,
            color: theme.colorScheme.error.withValues(alpha: 0.7),
          ),
          const SizedBox(height: 16),
          Text(
            message,
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ],
      ),
    );
  }
}
