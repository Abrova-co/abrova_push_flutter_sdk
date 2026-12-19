import 'package:abrova_push/abrova_push.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final messenger = TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  const channel = MethodChannel('ir.abrova.push/main');
  Map<String, dynamic>? stored;
  const press = {'actionId': 'track', 'title': 'T', 'body': 'B', 'data': {'orderId': '7'}, 'messageId': 'm1'};

  setUp(() async {
    stored = null;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method != 'getInitialAction') return null;
      final r = stored;
      stored = null;
      return r;
    });
    await AbrovaPush.init(const AbrovaPushConfig(apiKey: 'ab_live_test'));
  });

  Future<void> native(String method, Object? args) => messenger.handlePlatformMessage(
      channel.name, channel.codec.encodeMethodCall(MethodCall(method, args)), (_) {});

  test('the press the native side kept is returned once, complete', () async {
    stored = Map.of(press);
    final a = await AbrovaPush.getInitialAction();
    expect([a!.actionId, a.title, a.body, a.data, a.messageId], ['track', 'T', 'B', {'orderId': '7'}, 'm1']);
    expect(await AbrovaPush.getInitialAction(), isNull);
  });

  test('a press that reached Dart before the callback is kept; one the callback got is not', () async {
    await native('onNotificationAction', press);
    expect((await AbrovaPush.getInitialAction())?.actionId, 'track');
    expect(await AbrovaPush.getInitialAction(), isNull);

    final got = <String>[];
    AbrovaPush.onNotificationAction((e) => got.add(e.actionId));
    await native('onNotificationAction', press);
    expect(got, ['track']);
    expect(await AbrovaPush.getInitialAction(), isNull);
  });

  test('notificationTag fields', () {
    final m = AbrovaPushMessage.fromMap({'title': 't', 'body': 'b', 'notificationTag': 'x', 'notificationTagSilent': true});
    expect([m.notificationTag, m.notificationTagSilent], ['x', true]);
    expect(m.toMap()['notificationTag'], 'x');
    expect(const AbrovaPushMessage(title: 't', body: 'b').toMap().keys, isNot(contains('notificationTag')));
  });
}
