import 'deck_design.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// Reads the APK pairing QR displayed by the Windows companion.
Uri pairingEndpoint(String code) {
  final qr = Uri.tryParse(code);
  if (qr == null ||
      qr.scheme != 'android-stream-desk' ||
      qr.host != 'connect' ||
      qr.queryParameters['v'] != '1') {
    throw const FormatException('Windowsアプリの「APK」用QRを読み取ってください。');
  }
  final host = qr.queryParameters['host']?.trim() ?? '';
  final port = int.tryParse(qr.queryParameters['wsPort'] ?? '');
  final token = qr.queryParameters['token']?.trim() ?? '';
  if (host.isEmpty ||
      host.contains(RegExp(r'[/@?#\s]')) ||
      port == null ||
      port < 1024 ||
      port > 65535 ||
      token.isEmpty) {
    throw const FormatException('接続情報が足りません。Windows側でQRを開き直してください。');
  }
  return Uri(
    scheme: 'ws',
    host: host,
    port: port,
    path: '/',
    queryParameters: {
      'token': token,
      if (qr.queryParameters['pcId'] case final String id) 'pcId': id,
    },
  );
}

typedef DeckKey = ({
  String id,
  String label,
  String icon,
  String svg,
  String color,
  bool monitor,
  String metric,
  String sizing,
});
typedef DeckPage = ({String name, List<DeckKey> keys});

List<DeckPage> readPages(Map layout) {
  final pages = layout['pages'];
  final source = pages is List && pages.isNotEmpty ? pages : [layout];
  return [
    for (final (index, page) in source.whereType<Map>().indexed)
      (
        name:
            page['mobileName'] is String &&
                (page['mobileName'] as String).isNotEmpty
            ? page['mobileName'] as String
            : page['name'] is String && (page['name'] as String).isNotEmpty
            ? page['name'] as String
            : 'ページ ${index + 1}',
        keys: [
          if (page['buttons'] is List)
            for (final button in (page['buttons'] as List).whereType<Map>())
              (
                id: button['id']?.toString() ?? '',
                label:
                    button['mobileLabel']?.toString() ??
                    button['label']?.toString() ??
                    '',
                icon:
                    button['icon']?.toString() ??
                    button['emoji']?.toString() ??
                    '',
                svg: button['mobileSvg']?.toString() ?? '',
                color: button['backgroundColor']?.toString() ?? '',
                monitor: button['buttonKind'] == 'monitor',
                metric:
                    button['monitorConfig'] is Map &&
                        button['monitorConfig']['metricType'] == 'ram_percent'
                    ? 'ram_percent'
                    : 'cpu_percent',
                sizing: button['iconSizing']?.toString() ?? 'normal',
              ),
        ],
      ),
  ];
}

class DeckSession extends ChangeNotifier {
  Uri? _endpoint;
  void Function(String id, String name, String color)? onProfile;
  WebSocket? _socket;
  HttpClient? _client;
  Timer? _deadline;
  int _generation = 0;
  String status = '未接続';
  List<DeckPage> pages = [];
  bool ready = false;
  final metrics = <String, int>{};
  DeckDesign design = const DeckDesign();
  int rows = 3;
  int cols = 3;
  bool get canRetry => _endpoint != null && !ready && status != '接続中';
  String? get host => _endpoint?.host;

  Future<void> connect([Uri? endpoint]) async {
    _endpoint = endpoint ?? _endpoint;
    if (_endpoint == null) return;
    _clearConnection();
    final generation = _generation;
    status = '接続中';
    notifyListeners();
    _deadline = Timer(const Duration(seconds: 8), () {
      if (generation == _generation) _stop('接続がタイムアウトしました');
    });
    final client = _client = HttpClient()..findProxy = (_) => 'DIRECT';
    try {
      final socket = await WebSocket.connect(
        _endpoint!
            .replace(
              queryParameters: {'token': _endpoint!.queryParameters['token']!},
            )
            .toString(),
        customClient: client,
      );
      if (generation != _generation) {
        await socket.close();
        return;
      }
      _socket = socket;
      socket.pingInterval = const Duration(seconds: 10);
      socket.listen(
        (event) {
          if (generation != _generation || event is! String) return;
          try {
            final message = jsonDecode(event);
            if (message is! Map) return;
            final payload = message['payload'];
            switch (message['type']) {
              case 'auth_failed':
                _stop('QRを読み直してください');
              case 'sync_layout' when payload is Map:
                _deadline?.cancel();
                final profile = payload['pcProfile'];
                if (profile is Map &&
                    profile['id'] is String &&
                    profile['name'] is String &&
                    profile['color'] is String) {
                  onProfile?.call(
                    profile['id'],
                    profile['name'],
                    profile['color'],
                  );
                }
                rows = (payload['rows'] is int ? payload['rows'] as int : 3)
                    .clamp(1, 6);
                cols = (payload['cols'] is int ? payload['cols'] as int : 3)
                    .clamp(1, 8);
                design = DeckDesign.fromLayout(payload['design']);
                pages = readPages(payload);
                status = '接続済み';
                ready = true;
                notifyListeners();
              case 'metric_update' when payload is Map:
                for (final key in ['cpu_percent', 'ram_percent']) {
                  if (payload[key] is num) {
                    metrics[key] = (payload[key] as num).round();
                  }
                }
                if (pages.any((p) => p.keys.any((k) => k.monitor))) {
                  notifyListeners();
                }
              case 'toast' when payload is Map:
                status = (payload['message'] ?? payload['error'] ?? 'PCから通知')
                    .toString();
                notifyListeners();
              case 'ping':
                socket.add('{"type":"pong"}');
            }
          } on FormatException {
            _stop('PCからの応答を読み取れませんでした');
          }
        },
        onError: (Object _) {
          if (generation == _generation) _stop('接続が切れました');
        },
        onDone: () {
          if (generation == _generation) _stop('接続が切れました');
        },
      );
    } on Exception {
      if (generation == _generation) _stop('PCに接続できませんでした');
    }
  }

  void press(String id) {
    if (ready &&
        _socket?.readyState == WebSocket.open &&
        pages.any(
          (page) => page.keys.any(
            (key) => !key.monitor && id.isNotEmpty && key.id == id,
          ),
        )) {
      _socket!.add(
        jsonEncode({
          'type': 'press',
          'payload': {'id': id},
        }),
      );
    }
  }

  void _clearConnection() {
    _generation++;
    _deadline?.cancel();
    _socket?.close();
    _socket = null;
    _client?.close(force: true);
    _client = null;
    metrics.clear();
    ready = false;
    pages = [];
  }

  void _stop(String reason) {
    _clearConnection();
    status = reason;
    notifyListeners();
  }

  @override
  void dispose() {
    _clearConnection();
    super.dispose();
  }
}
