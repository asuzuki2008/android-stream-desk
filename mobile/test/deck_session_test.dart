import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smaho_deck/deck_session.dart';

void main() {
  test(
    'APK QR carries the pairing token, browser and unpaired QR are rejected',
    () {
      final endpoint = pairingEndpoint(
        'android-stream-desk://connect?v=1&host=192.168.1.2&wsPort=8089&token=a%2Bb',
      );
      expect(endpoint.queryParameters['token'], 'a+b');
      expect(endpoint.port, 8089);
      expect(
        () => pairingEndpoint('https://example.com'),
        throwsFormatException,
      );
      expect(
        () => pairingEndpoint(
          'android-stream-desk://connect?v=1&host=pc&wsPort=8089',
        ),
        throwsFormatException,
      );
    },
  );

  test('multi-page layouts take precedence over legacy buttons and retain monitor positions', () {
    final page = readPages({
      'buttons': [],
      'pages': [
        {
          'name': '仕事',
          'buttons': [
            {'id': 'a', 'label': 'メモ帳'},
            {'id': 'm', 'label': 'CPU', 'buttonKind': 'monitor'},
          ],
        },
      ],
    }).single;
    expect(page.name, '仕事');
    expect(page.keys.first.label, 'メモ帳');
    expect(page.keys.last.monitor, isTrue);
  });

  test(
    'paired socket only sends configured IDs after receiving the layout',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      final session = DeckSession();
      addTearDown(session.dispose);
      final requestFuture = server.first;
      final connecting = session.connect(
        Uri.parse('ws://127.0.0.1:${server.port}/?token=test'),
      );
      final request = await requestFuture;
      expect(request.uri.queryParameters['token'], 'test');
      final peer = await WebSocketTransformer.upgrade(request);
      addTearDown(peer.close);
      await connecting;
      expect(session.ready, isFalse);
      session.press('note');
      final state = Future.doWhile(() async {
        await Future<void>.delayed(const Duration(milliseconds: 5));
        return !session.ready;
      }).timeout(const Duration(seconds: 2));
      peer.add(
        jsonEncode({
          'type': 'sync_layout',
          'payload': {
            'buttons': [
              {'id': 'note', 'label': 'メモ帳'},
            ],
          },
        }),
      );
      await state;
      session.press('missing');
      session.press('note');
      expect(jsonDecode(await peer.first), {
        'type': 'press',
        'payload': {'id': 'note'},
      });
    },
  );
}
