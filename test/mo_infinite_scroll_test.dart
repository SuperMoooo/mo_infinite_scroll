import 'package:flutter_test/flutter_test.dart';
import 'package:mo_infinite_scroll/mo_infinite_scroll_controller.dart';

void main() {
  // ── Helpers ──────────────────────────────────────────────────────────────

  /// A simple in-memory fake fetcher. Returns [pageSize] items per page up to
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

  // ── fetchNextPage ─────────────────────────────────────────────────────────

  group('fetchNextPage', () {
    test('loads the first page', () async {
      final controller = MoInfiniteScrollController<int>();
      // totalItems == limit (10). The controller cannot know the list is
      // exhausted until the *next* fetch returns 0 items — so hasReachedEnd
      // is false after the first page.
      await controller.fetchNextPage(makeFetcher(totalItems: 10), 10);

      expect(controller.items, hasLength(10));
      expect(controller.currentPage, 2);
      expect(controller.isLoading, isFalse);
      expect(controller.hasError, isFalse);
      // hasReachedEnd is only set when a page returns FEWER items than limit.
      expect(controller.hasReachedEnd, isFalse);
    });

    test('sets hasReachedEnd when a page returns fewer items than limit',
        () async {
      final controller = MoInfiniteScrollController<int>();
      // 7 items, limit 10 → first fetch returns 7 < 10 → end detected.
      await controller.fetchNextPage(makeFetcher(totalItems: 7), 10);

      expect(controller.items, hasLength(7));
      expect(controller.hasReachedEnd, isTrue);
    });

    test('appends items across multiple pages', () async {
      final controller = MoInfiniteScrollController<int>();
      // 25 items, limit 10 → pages 1 & 2 return 10 each, page 3 returns 5 < 10.
      final fetcher = makeFetcher(totalItems: 25);

      await controller.fetchNextPage(fetcher, 10);
      expect(controller.items, hasLength(10));
      expect(controller.hasReachedEnd, isFalse);

      await controller.fetchNextPage(fetcher, 10);
      expect(controller.items, hasLength(20));
      expect(controller.hasReachedEnd, isFalse);

      await controller.fetchNextPage(fetcher, 10);
      expect(controller.items, hasLength(25));
      // Page 3 returned 5 < 10 → end is now detected.
      expect(controller.hasReachedEnd, isTrue);
    });

    test('does not fetch again once hasReachedEnd is true', () async {
      final controller = MoInfiniteScrollController<int>();
      // 5 < limit of 10 → end detected on first fetch.
      final fetcher = makeFetcher(totalItems: 5);

      await controller.fetchNextPage(fetcher, 10);
      expect(controller.hasReachedEnd, isTrue);

      await controller.fetchNextPage(fetcher, 10); // should be a no-op
      expect(controller.items, hasLength(5));
      expect(controller.currentPage, 2); // page should NOT have advanced
    });

    test('sets hasError on exception', () async {
      final controller = MoInfiniteScrollController<int>();
      final fetcher = makeFetcher(totalItems: 0, throwOnPage: 1);

      await controller.fetchNextPage(fetcher, 10);

      expect(controller.hasError, isTrue);
      expect(controller.lastError, isNotNull);
      expect(controller.items, isEmpty);
    });

    test('does not fetch again when hasError is true', () async {
      final controller = MoInfiniteScrollController<int>();
      int callCount = 0;
      Future<Never> fetcher(int page, int limit) async {
        callCount++;
        throw Exception('error');
      }

      await controller.fetchNextPage(fetcher, 10);
      await controller.fetchNextPage(fetcher, 10); // should be blocked

      expect(callCount, 1);
    });
  });

  // ── refresh ───────────────────────────────────────────────────────────────

  group('refresh', () {
    test('clears items and reloads from page 1', () async {
      final controller = MoInfiniteScrollController<int>();
      final fetcher = makeFetcher(totalItems: 20);

      await controller.fetchNextPage(fetcher, 10);
      await controller.fetchNextPage(fetcher, 10);
      expect(controller.items, hasLength(20));

      await controller.refresh(fetcher, 10);
      expect(controller.items, hasLength(10));
      expect(controller.currentPage, 2);
    });

    test('clears error state', () async {
      final controller = MoInfiniteScrollController<int>();
      int calls = 0;
      Future<List<int>> fetcher(int page, int limit) async {
        calls++;
        if (calls == 1) throw Exception('first call fails');
        return List.generate(limit, (i) => i);
      }

      await controller.fetchNextPage(fetcher, 5);
      expect(controller.hasError, isTrue);

      await controller.refresh(fetcher, 5);
      expect(controller.hasError, isFalse);
      expect(controller.items, hasLength(5));
    });
  });
}
