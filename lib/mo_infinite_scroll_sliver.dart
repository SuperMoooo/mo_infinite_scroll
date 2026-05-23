import 'package:flutter/material.dart';

import 'mo_infinite_scroll_controller.dart';
import 'placeholders/default_empty_placeholder.dart';
import 'placeholders/default_error_placeholder.dart';
import 'placeholders/default_loading_placeholder.dart';

/// A sliver variant of the infinite scroll list, designed to be placed inside
/// a [CustomScrollView].
///
/// Because it is a sliver, the parent [CustomScrollView] is responsible for
/// providing pull-to-refresh behaviour (e.g. via a [RefreshIndicator] wrapping
/// the [CustomScrollView], or a [CupertinoSliverRefreshControl] as a sibling
/// sliver).
///
/// ## Minimal usage
/// ```dart
/// CustomScrollView(
///   slivers: [
///     SliverAppBar(title: Text('Posts')),
///     MoInfiniteScrollSliver<Post>(
///       fetcher: (page, limit) => api.getPosts(page: page, limit: limit),
///       itemBuilder: (context, post) => PostCard(post: post),
///     ),
///   ],
/// )
/// ```
///
/// ## With pull-to-refresh controlled by the parent
/// ```dart
/// final _controller = MoInfiniteScrollController<Post>();
///
/// RefreshIndicator(
///   onRefresh: () => _controller.refresh(fetcher, limit),
///   child: CustomScrollView(
///     slivers: [
///       MoInfiniteScrollSliver<Post>(
///         controller: _controller,
///         fetcher: fetcher,
///         itemBuilder: (context, post) => PostCard(post: post),
///       ),
///     ],
///   ),
/// )
/// ```
class MoInfiniteScrollSliver<T> extends StatefulWidget {
  /// Creates a [MoInfiniteScrollSliver].
  const MoInfiniteScrollSliver({
    super.key,

    // ── Required ────────────────────────────────────────────────────────────
    required this.fetcher,
    required this.itemBuilder,

    // ── Pagination ──────────────────────────────────────────────────────────

    /// Number of items to request per page. Passed directly to [fetcher].
    /// Defaults to 20.
    this.limit = 20,

    /// How many items from the end should trigger a pre-fetch.
    /// Defaults to 3.
    this.prefetchOffset = 3,

    // ── External controller ─────────────────────────────────────────────────

    /// Optional external controller. Expose this to allow the parent widget
    /// (e.g. a [RefreshIndicator]) to call [MoInfiniteScrollController.refresh].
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

    /// Widget shown at the bottom of the list while loading more pages.
    /// Defaults to a centred [CircularProgressIndicator].
    this.loadingMoreIndicator,

    /// Optional separator builder, mirroring [SliverList] usage.
    this.separatorBuilder,
  });

  // ── Required parameters ────────────────────────────────────────────────────

  /// Called whenever a new page is needed.
  ///
  /// [page] is 1-based. Return an empty list (or fewer items than [limit])
  /// to signal the end of the data.
  final PageFetcher<T> fetcher;

  /// Builds a single item widget.
  final Widget Function(BuildContext context, T item) itemBuilder;

  // ── Optional parameters ────────────────────────────────────────────────────

  /// Number of items to request per page. Passed directly to [fetcher].
  /// Defaults to 20.
  final int limit;

  /// How many items from the end should trigger a pre-fetch.
  /// Defaults to 3.
  final int prefetchOffset;

  /// Optional external controller. Expose this to allow the parent widget to
  /// trigger refreshes from outside the sliver.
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

  /// Optional widget displayed at the end of the list when more items are
  /// being fetched (pagination loading indicator). If null, no indicator
  /// is shown.
  final Widget? loadingMoreIndicator;

  /// Optional separator builder, mirroring [SliverList] usage.
  final Widget Function(BuildContext context, int index)? separatorBuilder;

  @override
  State<MoInfiniteScrollSliver<T>> createState() =>
      _SliverInfiniteScrollFlowState<T>();
}

class _SliverInfiniteScrollFlowState<T>
    extends State<MoInfiniteScrollSliver<T>> {
  late MoInfiniteScrollController<T> _controller;
  bool _ownsController = false;

  @override
  void initState() {
    super.initState();
    _resolveController();
    _controller.fetchNextPage(widget.fetcher, widget.limit);
  }

  @override
  void didUpdateWidget(covariant MoInfiniteScrollSliver<T> oldWidget) {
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

  void _maybePrefetch(int index) {
    final itemCount = _controller.items.length;
    if (index >= itemCount - widget.prefetchOffset &&
        !_controller.hasReachedEnd) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _controller.fetchNextPage(widget.fetcher, widget.limit);
      });
    }
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final items = _controller.items;
    final isLoading = _controller.isLoading;
    final hasError = _controller.hasError;

    // ── Full-screen placeholder states rendered as slivers ──────────────────
    if (isLoading && items.isEmpty) {
      return SliverFillRemaining(
        child: widget.loadingPlaceholder ?? const DefaultLoadingPlaceholder(),
      );
    }

    if (!isLoading && !hasError && items.isEmpty) {
      return SliverFillRemaining(
        child: widget.emptyPlaceholder ?? const DefaultEmptyPlaceholder(),
      );
    }

    if (hasError && items.isEmpty) {
      return SliverFillRemaining(
        child: widget.errorPlaceholder ??
            DefaultErrorPlaceholder(
              onRetry: () =>
                  _controller.fetchNextPage(widget.fetcher, widget.limit),
            ),
      );
    }

    // ── Sliver list ─────────────────────────────────────────────────────────
    final showBottomIndicator = isLoading && items.isNotEmpty;

    if (widget.separatorBuilder != null) {
      // Separated sliver list.
      final separatedCount = items.isEmpty
          ? 0
          : items.length * 2 - 1 + (showBottomIndicator ? 1 : 0);

      return SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            if (showBottomIndicator && index == separatedCount - 1) {
              return _buildBottomIndicator();
            }
            if (index.isOdd) {
              return widget.separatorBuilder!(context, index ~/ 2);
            }
            final itemIndex = index ~/ 2;
            _maybePrefetch(itemIndex);
            return widget.itemBuilder(context, items[itemIndex]);
          },
          childCount: separatedCount,
        ),
      );
    }

    final int itemCount = items.length + (showBottomIndicator ? 1 : 0);

    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          if (showBottomIndicator && index == items.length) {
            return _buildBottomIndicator();
          }
          _maybePrefetch(index);
          return widget.itemBuilder(context, items[index]);
        },
        childCount: itemCount,
      ),
    );
  }

  Widget _buildBottomIndicator() {
    return widget.loadingMoreIndicator ??
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 16),
          child: Center(child: CircularProgressIndicator()),
        );
  }
}
