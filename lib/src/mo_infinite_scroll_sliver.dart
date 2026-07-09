import 'package:flutter/material.dart';

import 'mo_infinite_scroll_controller.dart';
import 'placeholders/default_empty_placeholder.dart';
import 'placeholders/default_error_placeholder.dart';
import 'placeholders/default_load_more_error.dart';
import 'placeholders/default_loading_placeholder.dart';

/// A sliver variant of the infinite scroll list, designed to be placed inside
/// a [CustomScrollView].
///
/// It follows the scroll axis of the parent [CustomScrollView], so it works
/// in both vertical and horizontal scroll views.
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
///   onRefresh: _controller.refresh,
///   child: CustomScrollView(
///     slivers: [
///       MoInfiniteScrollSliver<Post>(
///         controller: _controller,
///         fetcher: (page, limit) => api.getPosts(page: page, limit: limit),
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
    required this.fetcher,
    required this.itemBuilder,
    this.limit = 20,
    this.prefetchOffset = 3,
    this.controller,
    this.loadingPlaceholder,
    this.emptyPlaceholder,
    this.errorPlaceholder,
    this.loadingMoreIndicator,
    this.errorMoreIndicator,
    this.separatorBuilder,
  });

  // ── Required parameters ────────────────────────────────────────────────────

  /// Called whenever a new page is needed.
  ///
  /// The page number is 1-based. Return an empty list (or fewer items than
  /// [limit]) to signal the end of the data.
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

  /// Optional external controller. Expose this to allow the parent widget
  /// (e.g. a [RefreshIndicator]) to call [MoInfiniteScrollController.refresh].
  final MoInfiniteScrollController<T>? controller;

  /// Widget shown while the very first page is loading.
  /// Defaults to [DefaultLoadingPlaceholder].
  final Widget? loadingPlaceholder;

  /// Widget shown when the list is empty after a successful fetch.
  /// Defaults to [DefaultEmptyPlaceholder].
  final Widget? emptyPlaceholder;

  /// Widget shown when the *first* page fails to load.
  /// Defaults to [DefaultErrorPlaceholder] with a working retry button.
  final Widget? errorPlaceholder;

  /// Widget shown at the end of the list while loading more pages.
  /// Defaults to a centred [CircularProgressIndicator].
  final Widget? loadingMoreIndicator;

  /// Widget shown at the end of the list when loading the *next* page fails
  /// (items are already visible). Defaults to [DefaultLoadMoreError] with a
  /// retry button.
  final Widget? errorMoreIndicator;

  /// Separator builder, mirroring [ListView.separated].
  final Widget Function(BuildContext context, int index)? separatorBuilder;

  @override
  State<MoInfiniteScrollSliver<T>> createState() =>
      _MoInfiniteScrollSliverState<T>();
}

class _MoInfiniteScrollSliverState<T> extends State<MoInfiniteScrollSliver<T>> {
  late MoInfiniteScrollController<T> _controller;
  bool _ownsController = false;

  @override
  void initState() {
    super.initState();
    _resolveController();
  }

  @override
  void didUpdateWidget(covariant MoInfiniteScrollSliver<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _detachController();
      _resolveController();
    } else if (oldWidget.fetcher != widget.fetcher ||
        oldWidget.limit != widget.limit) {
      _controller.attach(widget.fetcher, widget.limit);
    }
  }

  @override
  void dispose() {
    _detachController();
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
    _controller.attach(widget.fetcher, widget.limit);

    // Kick off the first fetch, unless the controller already holds state
    // (e.g. it is shared with another widget or was pre-populated).
    if (_controller.itemCount == 0 &&
        !_controller.isLoading &&
        !_controller.hasError &&
        !_controller.hasReachedEnd) {
      _controller.fetchNextPage();
    }
  }

  void _detachController() {
    _controller.removeListener(_onControllerUpdate);
    if (_ownsController) {
      _controller.dispose();
    }
  }

  void _onControllerUpdate() {
    if (mounted) setState(() {});
  }

  /// Triggers a pre-fetch when the user is [prefetchOffset] items from the
  /// end. Scheduled after the current frame to avoid notifying during build.
  void _maybePrefetch(int index, int itemCount) {
    if (index < itemCount - widget.prefetchOffset) return;
    if (_controller.hasReachedEnd ||
        _controller.isLoading ||
        _controller.hasError) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _controller.fetchNextPage();
    });
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final items = _controller.items;
    final itemCount = _controller.itemCount;
    final isLoading = _controller.isLoading;
    final hasError = _controller.hasError;

    // ── Full-screen placeholder states rendered as slivers ──────────────────
    if (isLoading && itemCount == 0) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: widget.loadingPlaceholder ?? const DefaultLoadingPlaceholder(),
      );
    }

    if (hasError && itemCount == 0) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: widget.errorPlaceholder ??
            DefaultErrorPlaceholder(onRetry: _controller.retry),
      );
    }

    if (itemCount == 0) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: widget.emptyPlaceholder ?? const DefaultEmptyPlaceholder(),
      );
    }

    // ── Sliver list ─────────────────────────────────────────────────────────
    // Total slots = items + optional tail (loading indicator or error row).
    final showErrorTail = hasError;
    final hasTail = isLoading || showErrorTail;

    if (widget.separatorBuilder != null) {
      // Separated variant: each real item has a separator; the tail does not.
      final separatedCount = itemCount * 2 - 1 + (hasTail ? 1 : 0);

      return SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            if (hasTail && index == separatedCount - 1) {
              return _buildTail(showErrorTail);
            }
            if (index.isOdd) {
              return widget.separatorBuilder!(context, index ~/ 2);
            }
            final itemIndex = index ~/ 2;
            _maybePrefetch(itemIndex, itemCount);
            return widget.itemBuilder(context, items[itemIndex]);
          },
          childCount: separatedCount,
        ),
      );
    }

    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          if (hasTail && index == itemCount) {
            return _buildTail(showErrorTail);
          }
          _maybePrefetch(index, itemCount);
          return widget.itemBuilder(context, items[index]);
        },
        childCount: itemCount + (hasTail ? 1 : 0),
      ),
    );
  }

  Widget _buildTail(bool isError) {
    if (isError) {
      return widget.errorMoreIndicator ??
          DefaultLoadMoreError(onRetry: _controller.retry);
    }
    return widget.loadingMoreIndicator ??
        const Padding(
          padding: EdgeInsets.all(16),
          child: Center(child: CircularProgressIndicator()),
        );
  }
}
