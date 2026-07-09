import 'dart:collection';

import 'package:flutter/foundation.dart';

/// Signature for a function that fetches a page of items.
///
/// [page] is the 1-based page number to fetch.
/// [limit] is the maximum number of items per page.
///
/// Return a list of items. Return an empty list (or fewer items than [limit])
/// to signal that no more pages are available.
typedef PageFetcher<T> = Future<List<T>> Function(int page, int limit);

/// Controls the pagination state for [MoInfiniteScroll] and
/// [MoInfiniteScrollSliver].
///
/// You can optionally create and manage a controller yourself to call
/// [refresh] or [retry] from outside the widget (e.g., from an AppBar
/// action). If you do not provide one, the widget creates its own internally.
///
/// The widget automatically attaches its `fetcher` and `limit` to the
/// controller, so [refresh], [retry], and [fetchNextPage] take no arguments:
///
/// ```dart
/// final controller = MoInfiniteScrollController<MyItem>();
///
/// // Refresh from anywhere:
/// controller.refresh();
/// ```
class MoInfiniteScrollController<T> extends ChangeNotifier {
  /// Creates a [MoInfiniteScrollController].
  MoInfiniteScrollController();

  // ── Configuration (attached by the widget) ──────────────────────────────────

  PageFetcher<T>? _fetcher;
  int _limit = 20;

  // ── Internal state ──────────────────────────────────────────────────────────

  final List<T> _items = [];

  /// All items loaded so far, as a read-only view (no copy is made).
  late final List<T> items = UnmodifiableListView(_items);

  /// The number of items loaded so far.
  int get itemCount => _items.length;

  int _currentPage = 1;

  /// The next page number that will be fetched.
  int get currentPage => _currentPage;

  bool _isLoading = false;

  /// Whether a fetch is currently in progress.
  bool get isLoading => _isLoading;

  bool _hasError = false;

  /// Whether the last fetch resulted in an error.
  bool get hasError => _hasError;

  Object? _lastError;

  /// The error thrown by the last failed fetch, if any.
  Object? get lastError => _lastError;

  bool _hasReachedEnd = false;

  /// Whether the last fetch returned fewer items than the page limit,
  /// signalling that no more pages are available.
  bool get hasReachedEnd => _hasReachedEnd;

  /// Incremented on every [refresh] so that responses from fetches that were
  /// in flight before the refresh are discarded instead of being appended to
  /// the fresh list.
  int _generation = 0;

  bool _disposed = false;

  // ── Public API ───────────────────────────────────────────────────────────────

  /// Connects this controller to a [fetcher] and page [limit].
  ///
  /// Called automatically by [MoInfiniteScroll] and [MoInfiniteScrollSliver];
  /// you only need to call it yourself when using the controller without a
  /// widget (e.g., in tests).
  void attach(PageFetcher<T> fetcher, int limit) {
    _fetcher = fetcher;
    _limit = limit;
  }

  /// Resets the controller back to page 1 and fetches the first page.
  ///
  /// Any fetch that is still in flight is invalidated: its result will be
  /// discarded when it completes.
  Future<void> refresh() {
    _ensureAttached();
    _generation++;
    _items.clear();
    _currentPage = 1;
    _hasReachedEnd = false;
    _hasError = false;
    _lastError = null;
    _isLoading = false;
    return _fetch();
  }

  /// Fetches the next page and appends the results to [items].
  ///
  /// Does nothing if a fetch is already in progress, an error is pending
  /// (call [retry] instead), or the end of the list has been reached.
  Future<void> fetchNextPage() {
    _ensureAttached();
    if (_isLoading || _hasError || _hasReachedEnd) return Future.value();
    return _fetch();
  }

  /// Clears the error state and fetches the failed page again.
  ///
  /// Does nothing if a fetch is already in progress or the end of the list
  /// has been reached.
  Future<void> retry() {
    _ensureAttached();
    if (_isLoading || _hasReachedEnd) return Future.value();
    _hasError = false;
    _lastError = null;
    return _fetch();
  }

  // ── Private helpers ──────────────────────────────────────────────────────────

  void _ensureAttached() {
    if (_fetcher == null) {
      throw StateError(
        'MoInfiniteScrollController is not attached to a fetcher yet. '
        'Pass the controller to a MoInfiniteScroll / MoInfiniteScrollSliver '
        'widget first, or call attach() manually.',
      );
    }
  }

  Future<void> _fetch() async {
    final generation = _generation;
    _isLoading = true;
    _hasError = false;
    _lastError = null;
    _notify();

    try {
      final newItems = await _fetcher!(_currentPage, _limit);
      if (generation != _generation || _disposed) return;

      _items.addAll(newItems);
      _currentPage++;

      // If fewer items than the limit were returned, we have reached the end.
      if (newItems.length < _limit) {
        _hasReachedEnd = true;
      }
    } catch (error) {
      if (generation != _generation || _disposed) return;
      _hasError = true;
      _lastError = error;
    } finally {
      if (generation == _generation && !_disposed) {
        _isLoading = false;
        _notify();
      }
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
