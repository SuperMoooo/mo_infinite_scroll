import 'package:flutter/material.dart';
import 'package:mo_infinite_scroll/mo_infinite_scroll_controller.dart';

import 'placeholders/default_empty_placeholder.dart';
import 'placeholders/default_error_placeholder.dart';
import 'placeholders/default_loading_placeholder.dart';

/// A standalone infinite-scroll list with built-in pull-to-refresh.
///
/// ## Minimal usage
/// ```dart
/// InfiniteScrollFlow<Post>(
///   fetcher: (page, limit) => api.getPosts(page: page, limit: limit),
///   itemBuilder: (context, post) => PostCard(post: post),
/// )
/// ```
///
/// ## With a custom controller (so you can trigger refresh externally)
/// ```dart
/// final _controller = InfiniteScrollController<Post>();
///
/// InfiniteScrollFlow<Post>(
///   controller: _controller,
///   fetcher: (page, limit) => api.getPosts(page: page, limit: limit),
///   itemBuilder: (context, post) => PostCard(post: post),
/// )
///
/// // Somewhere else:
/// _controller.refresh(...);
/// ```
class InfiniteScrollFlow<T> extends StatefulWidget {
  /// Creates an [InfiniteScrollFlow].
  const InfiniteScrollFlow({
    super.key,

    // ── Required ────────────────────────────────────────────────────────────
    required this.fetcher,
    required this.itemBuilder,

    // ── Pagination ──────────────────────────────────────────────────────────

    /// Number of items to request per page. Passed directly to [fetcher].
    /// Defaults to 20.
    this.limit = 20,

    /// How many items from the bottom of the list should trigger a pre-fetch.
    /// For example, a value of 3 means fetching starts when 3 items remain
    /// before the last visible item. Defaults to 3.
    this.prefetchOffset = 3,

    // ── External controller ─────────────────────────────────────────────────

    /// Optional external controller. If not provided, the widget manages its
    /// own internal controller.
    this.controller,

    // ── Placeholders ────────────────────────────────────────────────────────

    /// Widget shown while the very first page is loading.
    /// Defaults to [DefaultLoadingPlaceholder].
    this.loadingPlaceholder,

    /// Widget shown when the list is empty after a successful fetch.
    /// Defaults to [DefaultEmptyPlaceholder].
    this.emptyPlaceholder,

    /// Widget shown when a fetch throws an error.
    /// Defaults to [DefaultErrorPlaceholder].
    this.errorPlaceholder,

    // ── List customisation ──────────────────────────────────────────────────

    /// Widget shown at the bottom of the list while loading more pages.
    /// Defaults to a centred [CircularProgressIndicator].
    this.loadingMoreIndicator,

    /// Padding applied to the underlying [ListView].
    this.padding,

    /// Physics for the underlying [ListView].
    this.physics,

    /// Separator builder, mirroring [ListView.separated].
    this.separatorBuilder,
  });

  // ── Required parameters ────────────────────────────────────────────────────

  /// Called whenever a new page is needed.
  ///
  /// [page] is 1-based. Return an empty list (or a list shorter than [limit])
  /// to signal the end of the data.
  final PageFetcher<T> fetcher;

  /// Builds a single item widget.
  final Widget Function(BuildContext context, T item) itemBuilder;

  // ── Optional parameters ────────────────────────────────────────────────────

  /// Number of items to request per page. Passed directly to [fetcher].
  /// Defaults to 20.
  final int limit;

  /// How many items from the bottom of the list should trigger a pre-fetch.
  /// Defaults to 3.
  final int prefetchOffset;

  /// Optional external controller. If not provided, the widget manages its
  /// own internal controller.
  final MoInfiniteScrollController<T>? controller;

  /// Widget shown while the very first page is loading.
  /// Defaults to [DefaultLoadingPlaceholder].
  final Widget? loadingPlaceholder;

  /// Widget shown when the list is empty after a successful fetch.
  /// Defaults to [DefaultEmptyPlaceholder].
  final Widget? emptyPlaceholder;

  /// Widget shown when a fetch throws an error.
  /// Defaults to [DefaultErrorPlaceholder].
  final Widget? errorPlaceholder;

  /// Widget shown at the bottom of the list while loading more pages.
  /// Defaults to a centred [CircularProgressIndicator].
  final Widget? loadingMoreIndicator;

  /// Padding applied to the underlying [ListView].
  final EdgeInsetsGeometry? padding;

  /// Physics for the underlying [ListView].
  final ScrollPhysics? physics;

  /// Separator builder, mirroring [ListView.separated].
  final Widget Function(BuildContext context, int index)? separatorBuilder;

  @override
  State<InfiniteScrollFlow<T>> createState() => _InfiniteScrollFlowState<T>();
}

class _InfiniteScrollFlowState<T> extends State<InfiniteScrollFlow<T>> {
  late MoInfiniteScrollController<T> _controller;
  bool _ownsController = false;

  @override
  void initState() {
    super.initState();
    _resolveController();
    // Kick off the first fetch.
    _controller.fetchNextPage(widget.fetcher, widget.limit);
  }

  @override
  void didUpdateWidget(covariant InfiniteScrollFlow<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _disposeOwnedController();
      _resolveController();
    }
  }

  @override
  void dispose() {
    _disposeOwnedController();
    super.dispose();
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  void _resolveController() {
    if (widget.controller != null) {
      _controller = widget.controller!;
      _ownsController = false;
    } else {
      _controller = MoInfiniteScrollController<T>();
      _ownsController = true;
    }
    _controller.addListener(_onControllerUpdate);
  }

  void _disposeOwnedController() {
    _controller.removeListener(_onControllerUpdate);
    if (_ownsController) {
      _controller.dispose();
    }
  }

  void _onControllerUpdate() {
    if (mounted) setState(() {});
  }

  /// Called by the [RefreshIndicator] when the user pulls to refresh.
  Future<void> _onRefresh() {
    return _controller.refresh(widget.fetcher, widget.limit);
  }

  /// Checks whether we should pre-fetch the next page based on the current
  /// scroll position.
  bool _shouldPrefetch(int index) {
    final itemCount = _controller.items.length;
    return index >= itemCount - widget.prefetchOffset;
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final items = _controller.items;
    final isLoading = _controller.isLoading;
    final hasError = _controller.hasError;

    // ── Full-screen placeholder states ──────────────────────────────────────
    if (isLoading && items.isEmpty) {
      return widget.loadingPlaceholder ?? const DefaultLoadingPlaceholder();
    }

    if (!isLoading && !hasError && items.isEmpty) {
      return widget.emptyPlaceholder ?? const DefaultEmptyPlaceholder();
    }

    if (hasError && items.isEmpty) {
      return widget.errorPlaceholder ??
          DefaultErrorPlaceholder(
            onRetry: () =>
                _controller.fetchNextPage(widget.fetcher, widget.limit),
          );
    }

    // ── List ────────────────────────────────────────────────────────────────
    // Total slots = items + optional bottom indicator.
    final showBottomIndicator = isLoading && items.isNotEmpty;
    final int itemCount = items.length + (showBottomIndicator ? 1 : 0);

    Widget list;

    if (widget.separatorBuilder != null) {
      // Separated variant: each real item has a separator; the bottom
      // indicator does not.
      final separatedCount = items.isEmpty
          ? 0
          : items.length * 2 - 1 + (showBottomIndicator ? 1 : 0);

      list = ListView.builder(
        padding: widget.padding,
        physics: widget.physics,
        itemCount: separatedCount,
        itemBuilder: (context, index) {
          // Bottom loading indicator occupies the last slot.
          if (showBottomIndicator && index == separatedCount - 1) {
            return _buildBottomIndicator();
          }

          // Odd indices are separators.
          if (index.isOdd) {
            return widget.separatorBuilder!(context, index ~/ 2);
          }

          final itemIndex = index ~/ 2;
          _maybePrefetch(itemIndex);
          return widget.itemBuilder(context, items[itemIndex]);
        },
      );
    } else {
      list = ListView.builder(
        padding: widget.padding,
        physics: widget.physics,
        itemCount: itemCount,
        itemBuilder: (context, index) {
          if (showBottomIndicator && index == items.length) {
            return _buildBottomIndicator();
          }
          _maybePrefetch(index);
          return widget.itemBuilder(context, items[index]);
        },
      );
    }

    return RefreshIndicator(
      onRefresh: _onRefresh,
      child: list,
    );
  }

  /// Triggers a pre-fetch when the user is [prefetchOffset] items from the end.
  void _maybePrefetch(int index) {
    if (_shouldPrefetch(index) && !_controller.hasReachedEnd) {
      // Schedule after the current frame to avoid calling setState during build.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _controller.fetchNextPage(widget.fetcher, widget.limit);
      });
    }
  }

  Widget _buildBottomIndicator() {
    return widget.loadingMoreIndicator ??
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 16),
          child: Center(child: CircularProgressIndicator()),
        );
  }
}
