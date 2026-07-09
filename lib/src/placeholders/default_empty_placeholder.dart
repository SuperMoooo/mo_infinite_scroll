import 'package:flutter/material.dart';

/// The default widget shown when the list is empty after a successful fetch.
///
/// Displays a centred column with an inbox icon and a short message.
///
/// You can replace this with any widget via the [emptyPlaceholder] parameter
/// on [MoInfiniteScroll] or [MoInfiniteScrollSliver].
class DefaultEmptyPlaceholder extends StatelessWidget {
  /// Creates a [DefaultEmptyPlaceholder].
  const DefaultEmptyPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.inbox_outlined,
            size: 64,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
          ),
          const SizedBox(height: 16),
          Text(
            'Nothing here yet',
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
            ),
          ),
        ],
      ),
    );
  }
}
