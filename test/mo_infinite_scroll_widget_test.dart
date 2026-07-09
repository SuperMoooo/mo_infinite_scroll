import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mo_infinite_scroll/mo_infinite_scroll.dart';

void main() {
  // ── Helpers ──────────────────────────────────────────────────────────────

  PageFetcher<int> makeFetcher({
    required int totalItems,
    Set<int> throwOnPages = const {},
  }) {
    final failedOnce = <int>{};
    return (page, limit) async {
      // Each failing page throws only on its first attempt so retry succeeds.
      if (throwOnPages.contains(page) && failedOnce.add(page)) {
        throw Exception('Network error on page $page');
      }
      final start = (page - 1) * limit;
      if (start >= totalItems) return [];
      final end = (start + limit).clamp(0, totalItems);
      return List.generate(end - start, (i) => start + i);
    };
  }

  Widget wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

  Widget buildList({
    required PageFetcher<int> fetcher,
    Axis scrollDirection = Axis.vertical,
    MoInfiniteScrollController<int>? controller,
  }) {
    return wrap(
      MoInfiniteScroll<int>(
        fetcher: fetcher,
        controller: controller,
        limit: 10,
        scrollDirection: scrollDirection,
        itemBuilder: (context, item) => SizedBox(
          height: 100,
          width: 100,
          child: Text('Item $item'),
        ),
      ),
    );
  }

  // ── Tests ─────────────────────────────────────────────────────────────────

  testWidgets('shows loading placeholder, then the first page',
      (tester) async {
    await tester.pumpWidget(buildList(fetcher: makeFetcher(totalItems: 30)));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.text('Item 0'), findsOneWidget);
  });

  testWidgets('shows empty placeholder when the first page is empty',
      (tester) async {
    await tester.pumpWidget(buildList(fetcher: makeFetcher(totalItems: 0)));
    await tester.pumpAndSettle();

    expect(find.byType(DefaultEmptyPlaceholder), findsOneWidget);
  });

  testWidgets('first-page error shows placeholder and retry recovers',
      (tester) async {
    await tester.pumpWidget(
      buildList(fetcher: makeFetcher(totalItems: 30, throwOnPages: {1})),
    );
    await tester.pumpAndSettle();

    expect(find.byType(DefaultErrorPlaceholder), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.byType(DefaultErrorPlaceholder), findsNothing);
    expect(find.text('Item 0'), findsOneWidget);
  });

  testWidgets(
      'next-page error shows an inline retry row and keeps loaded items',
      (tester) async {
    final controller = MoInfiniteScrollController<int>();
    await tester.pumpWidget(
      buildList(
        fetcher: makeFetcher(totalItems: 30, throwOnPages: {2}),
        controller: controller,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Item 0'), findsOneWidget);

    // Scroll towards the end to trigger the (failing) page 2 prefetch.
    await tester.fling(
        find.byType(ListView), const Offset(0, -600), 1000);
    await tester.pumpAndSettle();

    expect(controller.hasError, isTrue);
    expect(find.byType(DefaultLoadMoreError), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(controller.hasError, isFalse);
    expect(controller.itemCount, greaterThan(10));
  });

  testWidgets('scrolling to the end fetches more pages', (tester) async {
    final controller = MoInfiniteScrollController<int>();
    await tester.pumpWidget(
      buildList(
        fetcher: makeFetcher(totalItems: 30),
        controller: controller,
      ),
    );
    await tester.pumpAndSettle();
    // The first page does not fill past the prefetch threshold, so page 2 is
    // prefetched immediately, without any scrolling.
    expect(controller.itemCount, 20);

    // Scrolling to the bottom builds the trailing items → page 3 is fetched.
    // Two drags because the viewport's estimated max extent grows as
    // children are laid out (standard lazy-list behaviour).
    await tester.drag(find.byType(ListView), const Offset(0, -1300));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -1300));
    await tester.pumpAndSettle();

    expect(controller.itemCount, 30);
  });

  testWidgets('supports horizontal scrolling and paginates along the axis',
      (tester) async {
    final controller = MoInfiniteScrollController<int>();
    await tester.pumpWidget(
      buildList(
        fetcher: makeFetcher(totalItems: 30),
        controller: controller,
        scrollDirection: Axis.horizontal,
      ),
    );
    await tester.pumpAndSettle();

    final listView = tester.widget<ListView>(find.byType(ListView));
    expect(listView.scrollDirection, Axis.horizontal);
    // Horizontal lists must not be wrapped in a RefreshIndicator.
    expect(find.byType(RefreshIndicator), findsNothing);
    expect(find.text('Item 0'), findsOneWidget);

    await tester.fling(
        find.byType(ListView), const Offset(-600, 0), 1000);
    await tester.pumpAndSettle();

    expect(controller.itemCount, greaterThan(10));
  });

  testWidgets('pull-to-refresh works on a short vertical list',
      (tester) async {
    var fetchCount = 0;
    Future<List<int>> fetcher(int page, int limit) async {
      fetchCount++;
      return page == 1 ? [0, 1, 2] : [];
    }

    await tester.pumpWidget(buildList(fetcher: fetcher));
    await tester.pumpAndSettle();
    expect(fetchCount, 1);

    // 3 items of height 100 don't fill the viewport — the pull must still work.
    await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();

    expect(fetchCount, 2);
  });

  testWidgets('sliver variant loads pages inside a CustomScrollView',
      (tester) async {
    final controller = MoInfiniteScrollController<int>();
    await tester.pumpWidget(
      wrap(
        CustomScrollView(
          slivers: [
            MoInfiniteScrollSliver<int>(
              controller: controller,
              fetcher: makeFetcher(totalItems: 30),
              limit: 10,
              itemBuilder: (context, item) => SizedBox(
                height: 100,
                child: Text('Item $item'),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Item 0'), findsOneWidget);

    await tester.fling(
        find.byType(CustomScrollView), const Offset(0, -600), 1000);
    await tester.pumpAndSettle();

    expect(controller.itemCount, greaterThan(10));
  });
}
