import 'package:flutter/material.dart';

import 'mo_infinite_scroll_controller.dart';
import 'placeholders/default_empty_placeholder.dart';
import 'placeholders/default_error_placeholder.dart';
import 'placeholders/default_load_more_error.dart';
import 'placeholders/default_loading_placeholder.dart';

/// A standalone infinite-scroll list with built-in pull-to-refresh.
///
/// Supports both vertical and horizontal scrolling via [scrollDirection].
/// Pull-to-refresh is only available for vertical lists (a Material
/// [RefreshIndicator] only responds to vertical drags).
///
/// ## Minimal usage
/// ```dart
/// MoInfiniteScroll<Post>(
///   fetcher: (page, limit) => api.getPosts(page: page, limit: limit),
///   itemBuilder: (context, post) => PostCard(post: post),
/// )
/// ```
///
/// ## With a custom controller (so you can refresh externally)
/// ```dart
/// final _controller = MoInfiniteScrollController<Post>();
///
/// MoInfiniteScroll<Post>(
///   controller: _controller,
///   fetcher: (page, limit) => api.getPosts(page: page, limit: limit),
///   itemBuilder: (context, post) => PostCard(post: post),
/// )
///
/// // Somewhere else:
/// _controller.refresh();
/// ```
class MoInfiniteScroll<T> extends StatefulWidget {
  /// Creates a [MoInfiniteScroll].
  const MoInfiniteScroll({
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
    this.scrollDirection = Axis.vertical,
    this.reverse = false,
    this.shrinkWrap = false,
    this.pullToRefresh = true,
    this.scrollController,
    this.padding,
    this.physics,
  });

  // ── Required parameters ────────────────────────────────────────────────────

  /// Called whenever a new page is needed.
  ///
  /// The page number is 1-based. Return an empty list (or fewer items than
  /// [limit]) to signal the end of the data.
  final PageFetcher<T> fetcher;

  /// Builds a single item widget.
  final Widget Function(BuildContext context, T item) itemBuilder;

  // ── Pagination ─────────────────────────────────────────────────────────────

  /// Number of items to request per page. Passed directly to [fetcher].
  /// Defaults to 20.
  final int limit;

  /// How many items from the end of the list should trigger a pre-fetch.
  /// For example, a value of 3 starts fetching when the user is 3 items away
  /// from the last loaded item. Defaults to 3.
  final int prefetchOffset;

  /// Optional external controller. If not provided, the widget manages its
  /// own internal controller.
  final MoInfiniteScrollController<T>? controller;

  // ── Placeholders ───────────────────────────────────────────────────────────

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
  /// retry button. Provide a custom widget and call
  /// [MoInfiniteScrollController.retry] yourself to customise it.
  final Widget? errorMoreIndicator;

  // ── List customisation ─────────────────────────────────────────────────────

  /// Separator builder, mirroring [ListView.separated].
  final Widget Function(BuildContext context, int index)? separatorBuilder;

  /// The axis along which the list scrolls. Defaults to [Axis.vertical].
  final Axis scrollDirection;

  /// Whether the list scrolls in the reading direction. Defaults to false.
  final bool reverse;

  /// Whether the list should size itself to its children. Defaults to false.
  final bool shrinkWrap;

  /// Whether to wrap the list in a [RefreshIndicator]. Defaults to true.
  /// Ignored (always off) when [scrollDirection] is [Axis.horizontal].
  final bool pullToRefresh;

  /// Optional [ScrollController] for the underlying [ListView].
  final ScrollController? scrollController;

  /// Padding applied to the underlying [ListView].
  final EdgeInsetsGeometry? padding;

  /// Physics for the underlying [ListView]. When pull-to-refresh is active
  /// this defaults to [AlwaysScrollableScrollPhysics] so short lists can
  /// still be pulled.
  final ScrollPhysics? physics;

  @override
  State<MoInfiniteScroll<T>> createState() => _MoInfiniteScrollState<T>();
}

class _MoInfiniteScrollState<T> extends State<MoInfiniteScroll<T>> {
  late MoInfiniteScrollController<T> _controller;
  bool _ownsController = false;

  @override
  void initState() {
    super.initState();
    _resolveController();
  }

  @override
  void didUpdateWidget(covariant MoInfiniteScroll<T> oldWidget) {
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

    // ── Full-screen placeholder states ──────────────────────────────────────
    if (isLoading && itemCount == 0) {
      return widget.loadingPlaceholder ?? const DefaultLoadingPlaceholder();
    }

    if (hasError && itemCount == 0) {
      return widget.errorPlaceholder ??
          DefaultErrorPlaceholder(onRetry: _controller.retry);
    }

    if (itemCount == 0) {
      final empty =
          widget.emptyPlaceholder ?? const DefaultEmptyPlaceholder();
      // Keep the empty state scrollable so pull-to-refresh still works.
      if (_useRefreshIndicator) {
        return RefreshIndicator(
          onRefresh: _controller.refresh,
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: SizedBox(
                height: constraints.maxHeight,
                width: constraints.maxWidth,
                child: empty,
              ),
            ),
          ),
        );
      }
      return empty;
    }

    // ── List ────────────────────────────────────────────────────────────────
    // Total slots = items + optional tail (loading indicator or error row).
    final showLoadingTail = isLoading;
    final showErrorTail = hasError;
    final hasTail = showLoadingTail || showErrorTail;

    Widget list;

    if (widget.separatorBuilder != null) {
      // Separated variant: each real item has a separator; the tail does not.
      final separatedCount = itemCount * 2 - 1 + (hasTail ? 1 : 0);

      list = ListView.builder(
        scrollDirection: widget.scrollDirection,
        reverse: widget.reverse,
        shrinkWrap: widget.shrinkWrap,
        controller: widget.scrollController,
        padding: widget.padding,
        physics: _effectivePhysics,
        itemCount: separatedCount,
        itemBuilder: (context, index) {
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
      );
    } else {
      list = ListView.builder(
        scrollDirection: widget.scrollDirection,
        reverse: widget.reverse,
        shrinkWrap: widget.shrinkWrap,
        controller: widget.scrollController,
        padding: widget.padding,
        physics: _effectivePhysics,
        itemCount: itemCount + (hasTail ? 1 : 0),
        itemBuilder: (context, index) {
          if (hasTail && index == itemCount) {
            return _buildTail(showErrorTail);
          }
          _maybePrefetch(index, itemCount);
          return widget.itemBuilder(context, items[index]);
        },
      );
    }

    if (_useRefreshIndicator) {
      return RefreshIndicator(
        onRefresh: _controller.refresh,
        child: list,
      );
    }
    return list;
  }

  bool get _useRefreshIndicator =>
      widget.pullToRefresh && widget.scrollDirection == Axis.vertical;

  ScrollPhysics? get _effectivePhysics =>
      widget.physics ??
      (_useRefreshIndicator ? const AlwaysScrollableScrollPhysics() : null);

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
