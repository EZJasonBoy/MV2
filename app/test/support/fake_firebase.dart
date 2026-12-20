import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _CoreOptions {
  const _CoreOptions();

  List<Object?> encode() => const <Object?>[
    'test-api-key',
    '1:123:ios:abc',
    '123',
    'v2ex-maui2-test',
    null,
    null,
    null,
    null,
    null,
    null,
    null,
    null,
    null,
    null,
  ];
}

class _CoreResponse {
  const _CoreResponse();

  List<Object?> encode() => <Object?>[
    '[DEFAULT]',
    const _CoreOptions(),
    true,
    <String?, Object?>{
      'plugins.flutter.io/firebase_crashlytics': <String?, Object?>{
        'isCrashlyticsCollectionEnabled': true,
      },
    },
  ];
}

class _CorePigeonCodec extends StandardMessageCodec {
  const _CorePigeonCodec();

  @override
  void writeValue(WriteBuffer buffer, Object? value) {
    if (value is int) {
      buffer.putUint8(4);
      buffer.putInt64(value);
    } else if (value is _CoreOptions) {
      buffer.putUint8(129);
      writeValue(buffer, value.encode());
    } else if (value is _CoreResponse) {
      buffer.putUint8(130);
      writeValue(buffer, value.encode());
    } else {
      super.writeValue(buffer, value);
    }
  }
}

/// Captures calls sent through `FirebaseAnalytics` after `Mv2Telemetry.start()`.
class FakeFirebaseChannels {
  final List<({String name, Map<String, Object?> params})> analyticsEvents =
      <({String name, Map<String, Object?> params})>[];
  final List<String?> userIds = <String?>[];

  void install() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const coreCodec = _CorePigeonCodec();
    const stdCodec = StandardMessageCodec();

    messenger.setMockMessageHandler(
      'dev.flutter.pigeon.firebase_core_platform_interface.FirebaseCoreHostApi.initializeCore',
      (ByteData? message) async =>
          coreCodec.encodeMessage(<Object?>[<Object?>[const _CoreResponse()]]),
    );

    messenger.setMockMessageHandler(
      'dev.flutter.pigeon.firebase_crashlytics_platform_interface.FirebaseCrashlyticsHostApi.setCrashlyticsCollectionEnabled',
      (ByteData? message) async => stdCodec.encodeMessage(<Object?>[true]),
    );
    for (final method in const <String>['recordError', 'log', 'setCustomKey']) {
      messenger.setMockMessageHandler(
        'dev.flutter.pigeon.firebase_crashlytics_platform_interface.FirebaseCrashlyticsHostApi.$method',
        (ByteData? message) async => stdCodec.encodeMessage(<Object?>[null]),
      );
    }

    messenger.setMockMessageHandler(
      'dev.flutter.pigeon.firebase_analytics_platform_interface.FirebaseAnalyticsHostApi.setAnalyticsCollectionEnabled',
      (ByteData? message) async => stdCodec.encodeMessage(<Object?>[null]),
    );
    messenger.setMockMessageHandler(
      'dev.flutter.pigeon.firebase_analytics_platform_interface.FirebaseAnalyticsHostApi.logEvent',
      (ByteData? message) async {
        final args = stdCodec.decodeMessage(message) as List<Object?>?;
        final payload = (args?.first as Map<Object?, Object?>?) ?? const {};
        final eventName = payload['eventName'] as String? ?? '';
        final rawParams =
            payload['parameters'] as Map<Object?, Object?>? ?? const {};
        analyticsEvents.add((
          name: eventName,
          params: rawParams.map(
            (key, value) => MapEntry(key.toString(), value),
          ),
        ));
        return stdCodec.encodeMessage(<Object?>[null]);
      },
    );
    messenger.setMockMessageHandler(
      'dev.flutter.pigeon.firebase_analytics_platform_interface.FirebaseAnalyticsHostApi.setUserId',
      (ByteData? message) async {
        final args = stdCodec.decodeMessage(message) as List<Object?>?;
        userIds.add(args?.first as String?);
        return stdCodec.encodeMessage(<Object?>[null]);
      },
    );
  }

  void uninstall() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final channel in const <String>[
      'dev.flutter.pigeon.firebase_core_platform_interface.FirebaseCoreHostApi.initializeCore',
      'dev.flutter.pigeon.firebase_crashlytics_platform_interface.FirebaseCrashlyticsHostApi.setCrashlyticsCollectionEnabled',
      'dev.flutter.pigeon.firebase_crashlytics_platform_interface.FirebaseCrashlyticsHostApi.recordError',
      'dev.flutter.pigeon.firebase_crashlytics_platform_interface.FirebaseCrashlyticsHostApi.log',
      'dev.flutter.pigeon.firebase_crashlytics_platform_interface.FirebaseCrashlyticsHostApi.setCustomKey',
      'dev.flutter.pigeon.firebase_analytics_platform_interface.FirebaseAnalyticsHostApi.setAnalyticsCollectionEnabled',
      'dev.flutter.pigeon.firebase_analytics_platform_interface.FirebaseAnalyticsHostApi.logEvent',
      'dev.flutter.pigeon.firebase_analytics_platform_interface.FirebaseAnalyticsHostApi.setUserId',
    ]) {
      messenger.setMockMessageHandler(channel, null);
    }
  }
}
