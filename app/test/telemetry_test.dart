import 'package:flutter_test/flutter_test.dart';
import 'package:mv2/core/telemetry/mv2_telemetry.dart';

import 'support/fake_firebase.dart';

/// Firebase is not registered in `flutter test`, so booting telemetry exercises
/// the "no config" branch. What matters is that it degrades quietly and never
/// becomes a crash source itself.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('start() degrades quietly when Firebase is unavailable', () async {
    await Mv2Telemetry.start();

    expect(Mv2Telemetry.isReady, isFalse);
  });

  test('recording a non-fatal is a no-op while telemetry is off', () {
    expect(
      () => Mv2Telemetry.recordNonFatal(
        StateError('boom'),
        StackTrace.current,
        reason: 'test',
      ),
      returnsNormally,
    );
  });

  test('onReady queues callbacks until start() succeeds, then runs immediately', () async {
    final calls = <String>[];
    Mv2Telemetry.onReady(() => calls.add('queued-1'));
    Mv2Telemetry.onReady(() => calls.add('queued-2'));
    expect(calls, isEmpty);

    final firebase = FakeFirebaseChannels()..install();
    addTearDown(firebase.uninstall);

    await Mv2Telemetry.start();

    expect(Mv2Telemetry.isReady, isTrue);
    expect(calls, <String>['queued-1', 'queued-2']);

    Mv2Telemetry.onReady(() => calls.add('immediate'));
    expect(calls, <String>['queued-1', 'queued-2', 'immediate']);
  });
}
