import 'package:flutter/material.dart';

/// The default widget shown while the first page is loading.
///
/// Displays a centred [CircularProgressIndicator].
///
/// You can replace this with any widget via the [loadingPlaceholder] parameter
/// on [MoInfiniteScroll] or [MoInfiniteScrollSliver].
class DefaultLoadingPlaceholder extends StatelessWidget {
  /// Creates a [DefaultLoadingPlaceholder].
  const DefaultLoadingPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: CircularProgressIndicator(),
    );
  }
}
