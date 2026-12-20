import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mv2/features/reader/application/open_external_url.dart';
import 'package:mv2/features/topic/application/open_topic.dart';

void main() {
  testWidgets('openExternalUrl ignores bare fragments and javascript URIs', (
    tester,
  ) async {
    late BuildContext captured;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            captured = context;
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    await expectLater(openExternalUrl(captured, '#join'), completes);
    await expectLater(
      openExternalUrl(captured, 'javascript:void(0)'),
      completes,
    );
  });

  testWidgets(
    'openTopicFromRoute works when context is above GoRouter (deep link)',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      String? landed;
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(path: '/', builder: (_, _) => const SizedBox.shrink()),
          GoRoute(
            path: '/topic/:id',
            builder: (_, state) {
              landed = state.uri.toString();
              return const SizedBox.shrink();
            },
          ),
        ],
      );
      addTearDown(router.dispose);

      late BuildContext outerContext;
      await tester.pumpWidget(
        ProviderScope(
          child: MediaQuery(
            data: const MediaQueryData(size: Size(390, 844)),
            child: Builder(
              builder: (context) {
                outerContext = context;
                return MaterialApp.router(routerConfig: router);
              },
            ),
          ),
        ),
      );

      // outerContext sits above MaterialApp.router (no GoRouter ancestor).
      expect(GoRouter.maybeOf(outerContext), isNull);

      openTopicFromRoute(
        outerContext,
        '/topic/42?floor=3',
        source: 'deeplink',
        router: router,
      );
      await tester.pumpAndSettle();

      expect(landed, '/topic/42?floor=3');
    },
  );
}
