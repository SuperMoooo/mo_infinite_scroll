import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mo_infinite_scroll/mo_infinite_scroll.dart';

void main() {
  // ── Helpers ──────────────────────────────────────────────────────────────

  /// A simple in-memory fake fetcher. Returns [limit] items per page up to
  /// [totalItems] total.
  ///
  /// Pass [throwOnPage] to make a specific 1-based page number throw an error.
  PageFetcher<int> makeFetcher({
    required int totalItems,
    int throwOnPage = -1,
  }) {
    return (page, limit) async {
      if (page == throwOnPage) throw Exception('Network error');
      final start = (page - 1) * limit;
      if (start >= totalItems) return [];
      final end = (start + limit).clamp(0, totalItems);
      return List.generate(end - start, (i) => start + i);
    };
  }

  MoInfiniteScrollController<int> makeController(
    PageFetcher<int> fetcher, {
    int limit = 10,
  }) {
    final controller = MoInfiniteScrollController<int>();
    controller.attach(fetcher, limit);
    return controller;
  }

  // ── fetchNextPage ─────────────────────────────────────────────────────────

  group('fetchNextPage', () {
    test('loads the first page', () async {
      // totalItems == limit (10). The controller cannot know the list is
      // exhausted until the *next* fetch returns 0 items — so hasReachedEnd
      // is false after the first page.
      final controller = makeController(makeFetcher(totalItems: 10));
      await controller.fetchNextPage();

      expect(controller.items, hasLength(10));
      expect(controller.itemCount, 10);
      expect(controller.currentPage, 2);
      expect(controller.isLoading, isFalse);
      expect(controller.hasError, isFalse);
      // hasReachedEnd is only set when a page returns FEWER items than limit.
      expect(controller.hasReachedEnd, isFalse);
    });

    test('sets hasReachedEnd when a page returns fewer items than limit',
        () async {
      // 7 items, limit 10 → first fetch returns 7 < 10 → end detected.
      final controller = makeController(makeFetcher(totalItems: 7));
      await controller.fetchNextPage();

      expect(controller.items, hasLength(7));
      expect(controller.hasReachedEnd, isTrue);
    });

    test('appends items across multiple pages', () async {
      // 25 items, limit 10 → pages 1 & 2 return 10 each, page 3 returns 5 < 10.
      final controller = makeController(makeFetcher(totalItems: 25));

      await controller.fetchNextPage();
      expect(controller.items, hasLength(10));
      expect(controller.hasReachedEnd, isFalse);

      await controller.fetchNextPage();
      expect(controller.items, hasLength(20));
      expect(controller.hasReachedEnd, isFalse);

      await controller.fetchNextPage();
      expect(controller.items, hasLength(25));
      // Page 3 returned 5 < 10 → end is now detected.
      expect(controller.hasReachedEnd, isTrue);
    });

    test('does not fetch again once hasReachedEnd is true', () async {
      // 5 < limit of 10 → end detected on first fetch.
      final controller = makeController(makeFetcher(totalItems: 5));

      await controller.fetchNextPage();
      expect(controller.hasReachedEnd, isTrue);

      await controller.fetchNextPage(); // should be a no-op
      expect(controller.items, hasLength(5));
      expect(controller.currentPage, 2); // page should NOT have advanced
    });

    test('sets hasError on exception', () async {
      final controller =
          makeController(makeFetcher(totalItems: 0, throwOnPage: 1));

      await controller.fetchNextPage();

      expect(controller.hasError, isTrue);
      expect(controller.lastError, isNotNull);
      expect(controller.items, isEmpty);
    });

    test('does not fetch again when hasError is true', () async {
      int callCount = 0;
      Future<Never> fetcher(int page, int limit) async {
        callCount++;
        throw Exception('error');
      }

      final controller = makeController(fetcher);
      await controller.fetchNextPage();
      await controller.fetchNextPage(); // should be blocked

      expect(callCount, 1);
    });

    test('items view reflects new pages without copying', () async {
      final controller = makeController(makeFetcher(totalItems: 25));
      final view = controller.items;

      await controller.fetchNextPage();
      expect(view, hasLength(10));
      expect(() => view.add(99), throwsUnsupportedError);
    });

    test('throws a helpful error when not attached', () {
      final controller = MoInfiniteScrollController<int>();
      expect(controller.fetchNextPage, throwsStateError);
      expect(controller.refresh, throwsStateError);
      expect(controller.retry, throwsStateError);
    });
  });

  // ── retry ─────────────────────────────────────────────────────────────────

  group('retry', () {
    test('clears the error and fetches the failed page again', () async {
      int calls = 0;
      Future<List<int>> fetcher(int page, int limit) async {
        calls++;
        if (calls == 1) throw Exception('first call fails');
        return List.generate(limit, (i) => i);
      }

      final controller = makeController(fetcher, limit: 5);
      await controller.fetchNextPage();
      expect(controller.hasError, isTrue);

      await controller.retry();
      expect(controller.hasError, isFalse);
      expect(controller.lastError, isNull);
      expect(controller.items, hasLength(5));
      expect(controller.currentPage, 2);
    });

    test('retries the same page after a mid-list error', () async {
      // Page 2 fails once, then succeeds.
      int page2Calls = 0;
      Future<List<int>> fetcher(int page, int limit) async {
        if (page == 2 && page2Calls++ == 0) throw Exception('flaky');
        final start = (page - 1) * limit;
        return List.generate(limit, (i) => start + i);
      }

      final controller = makeController(fetcher);
      await controller.fetchNextPage(); // page 1 ok
      await controller.fetchNextPage(); // page 2 fails
      expect(controller.hasError, isTrue);
      expect(controller.items, hasLength(10));

      await controller.retry(); // page 2 again
      expect(controller.hasError, isFalse);
      expect(controller.items, hasLength(20));
    });
  });

  // ── refresh ───────────────────────────────────────────────────────────────

  group('refresh', () {
    test('clears items and reloads from page 1', () async {
      final controller = makeController(makeFetcher(totalItems: 20));

      await controller.fetchNextPage();
      await controller.fetchNextPage();
      expect(controller.items, hasLength(20));

      await controller.refresh();
      expect(controller.items, hasLength(10));
      expect(controller.currentPage, 2);
    });

    test('clears error state', () async {
      int calls = 0;
      Future<List<int>> fetcher(int page, int limit) async {
        calls++;
        if (calls == 1) throw Exception('first call fails');
        return List.generate(limit, (i) => i);
      }

      final controller = makeController(fetcher, limit: 5);
      await controller.fetchNextPage();
      expect(controller.hasError, isTrue);

      await controller.refresh();
      expect(controller.hasError, isFalse);
      expect(controller.items, hasLength(5));
    });

    test('discards the result of a fetch that was in flight', () async {
      final page1Gate = Completer<void>();
      var firstCall = true;
      Future<List<int>> fetcher(int page, int limit) async {
        if (firstCall) {
          firstCall = false;
          await page1Gate.future; // stall the first fetch
          return List.generate(limit, (i) => -1); // stale marker items
        }
        final start = (page - 1) * limit;
        return List.generate(limit, (i) => start + i);
      }

      final controller = makeController(fetcher, limit: 5);
      final staleFetch = controller.fetchNextPage(); // in flight, stalled
      final refreshDone = controller.refresh(); // invalidates it

      page1Gate.complete(); // stale response arrives late
      await staleFetch;
      await refreshDone;

      // Only the refreshed page 1 should be present — no stale -1 items.
      expect(controller.items, equals([0, 1, 2, 3, 4]));
      expect(controller.isLoading, isFalse);
      expect(controller.currentPage, 2);
    });
  });
}
