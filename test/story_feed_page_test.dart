import 'package:bluedot_app/features/home/models/blog_model.dart';
import 'package:bluedot_app/features/home/pages/story_feed_page.dart';
import 'package:bluedot_app/features/home/providers/home_provider.dart';
import 'package:bluedot_app/features/home/widgets/stories_swipe_home.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  testWidgets('Stories scroll vertically and open the selected article', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 560));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final longBody = List.filled(
      50,
      'A story about restoring a forest.',
    ).join(' ');
    final router = GoRouter(
      initialLocation: '/home/stories',
      routes: [
        GoRoute(
          path: '/home',
          builder: (_, _) => const Scaffold(body: Text('Home screen')),
        ),
        GoRoute(
          path: '/home/stories',
          builder: (_, _) => const StoriesSwipeHome(child: StoryFeedPage()),
        ),
        GoRoute(
          path: '/home/blog/:slug',
          builder: (_, state) => StoriesSwipeHome(
            child: Scaffold(
              body: Text('Article ${state.pathParameters['slug']}'),
            ),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          blogsProvider.overrideWith(
            (_) async => [
              BlogPost(
                id: 'first',
                slug: 'first',
                title: 'First story',
                excerpt: '<p>First article excerpt.</p>',
              ),
              BlogPost(
                id: 'second',
                slug: 'second',
                title: 'Second story',
                bodyText: longBody,
              ),
            ],
          ),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    final pageTitle = find.text('Blogs and stories');
    final initialX = tester.getTopLeft(pageTitle).dx;
    final drag = await tester.startGesture(const Offset(24, 220));
    await drag.moveBy(const Offset(40, 0));
    await tester.pump();
    expect(tester.getTopLeft(pageTitle).dx, greaterThan(initialX));
    await drag.cancel();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(pageTitle).dx, closeTo(initialX, 0.1));
    final preview = tester.widget<Text>(find.text('First article excerpt.'));
    expect(preview.maxLines, greaterThan(3));
    expect(find.text('Read more').hitTestable(), findsNothing);
    expect(preview.overflow, TextOverflow.ellipsis);
    expect(find.text('Second story').hitTestable(), findsNothing);
    await tester.fling(find.byType(PageView), const Offset(0, -420), 1000);
    await tester.pumpAndSettle();
    expect(find.text('Second story').hitTestable(), findsOneWidget);
    expect(find.text('First story').hitTestable(), findsNothing);
    expect(
      tester
          .getSize(
            find
                .ancestor(
                  of: find.byIcon(Icons.auto_stories_outlined).hitTestable(),
                  matching: find.byType(ColoredBox),
                )
                .first,
          )
          .height,
      lessThanOrEqualTo(300),
    );
    await tester.tap(find.text('Read more').hitTestable());
    await tester.pumpAndSettle();
    expect(find.text('Article second'), findsOneWidget);
    await tester.dragFrom(const Offset(24, 220), const Offset(240, 0));
    await tester.pumpAndSettle();
    expect(find.text('Home screen'), findsOneWidget);

    router.push('/home/stories');
    await tester.pumpAndSettle();
    await tester.dragFrom(const Offset(24, 220), const Offset(240, 0));
    await tester.pumpAndSettle();
    expect(find.text('Home screen'), findsOneWidget);
  });
}
