import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mv2/design_system/theme/mv2_theme.dart';
import 'package:mv2/features/nodes/application/nodes_providers.dart';
import 'package:mv2/features/nodes/presentation/nodes_page.dart';
import 'package:mv2/shared/models/models.dart';
import 'package:mv2/shared/models/node_visuals.dart';
import 'package:mv2/ui/components/node_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The 节点 tab must not build the whole ~1400-node directory: only the head of
/// the topic-count ranking is rendered, so pull-to-refresh cannot rebuild
/// thousands of cards and drop frames.
void main() {
  testWidgets('热门节点 caps the eager card list', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final container = ProviderContainer(
      overrides: [
        nodesProvider.overrideWith(
          (ref) async => <V2Node>[
            for (var i = 0; i < 40; i++)
              NodeVisuals.node(
                key: 'node$i',
                name: '节点 $i',
                topicCount: 1000 - i,
              ),
          ],
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: Mv2ThemeData.light(),
          home: const NodesPage(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(NodeCard), findsNWidgets(NodesPage.hotNodeLimit));
    expect(tester.takeException(), isNull);
  });
}
