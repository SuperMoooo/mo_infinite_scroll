import 'package:flutter/foundation.dart';

/// Signature for a function that fetches a page of items.
///
/// [page] is the 1-based page number to fetch.
/// [limit] is the maximum number of items per page.
///
/// Return a list of items. Return an empty list to signal that no more
/// pages are available.
typedef PageFetcher<T> = Future<List<T>> Function(int page, int limit);

/// Controls the pagination state for [InfiniteScrollFlow] and
/// [SliverInfiniteScrollFlow].
///
/// You can optionally create and manage a controller yourself to call
/// [refresh] from outside the widget (e.g., from an AppBar action).
/// If you do not provide one, the widget creates its own internally.
///
/// Example:
/// ```dart
/// final controller = MoInfiniteScrollController<MyItem>();
///
/// // Refresh from anywhere:
/// controller.refresh();
/// ```
class MoInfiniteScrollController<T> extends ChangeNotifier {
  /// Creates an [MoInfiniteScrollController].
  MoInfiniteScrollController();

  // ── Internal state ──────────────────────────────────────────────────────────

  final List<T> _items = [];

  /// All items loaded so far.
  List<T> get items => List.unmodifiable(_items);

  int _currentPage = 1;

  /// The next page number that will be fetched.
  int get currentPage => _currentPage;

  bool _isLoading = false;

  /// Whether a fetch is currently in progress.
  bool get isLoading => _isLoading;

  bool _hasError = false;

  /// Whether the last fetch resulted in an error.
  bool get hasError => _hasError;

  /// The error thrown by the last failed fetch, if any.
  Object? lastError;

  bool _hasReachedEnd = false;

  /// Whether the last fetch returned fewer items than [limit], signalling
  /// that no more pages are available.
  bool get hasReachedEnd => _hasReachedEnd;

  // ── Public API ───────────────────────────────────────────────────────────────

  /// Resets the controller back to page 1 and fetches the first page.
  ///
  /// Call this to implement pull-to-refresh behaviour.
  Future<void> refresh(PageFetcher<T> fetcher, int limit) async {
    _currentPage = 1;
    _items.clear();
    _hasReachedEnd = false;
    _hasError = false;
    lastError = null;
    await _fetch(fetcher, limit);
  }

  /// Fetches the next page and appends results to [items].
  ///
  /// Does nothing if a fetch is already in progress, an error is pending,
  /// or the end of the list has been reached.
  Future<void> fetchNextPage(PageFetcher<T> fetcher, int limit) async {
    if (_isLoading || _hasError || _hasReachedEnd) return;
    await _fetch(fetcher, limit);
  }

  // ── Private helpers ──────────────────────────────────────────────────────────

  Future<void> _fetch(PageFetcher<T> fetcher, int limit) async {
    _isLoading = true;
    _hasError = false;
    lastError = null;
    notifyListeners();

    try {
      final newItems = await fetcher(_currentPage, limit);

      _items.addAll(newItems);
      _currentPage++;

      // If fewer items than the limit were returned, we have reached the end.
      if (newItems.length < limit) {
        _hasReachedEnd = true;
      }
    } catch (error) {
      _hasError = true;
      lastError = error;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
