import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'deck_session.dart';

void main() => runApp(
  MaterialApp(
    title: 'Smaho Deck',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xff61daca),
        brightness: Brightness.dark,
      ),
    ),
    home: const DeckScreen(),
  ),
);

class DeckScreen extends StatefulWidget {
  const DeckScreen({super.key});

  @override
  State<DeckScreen> createState() => _DeckScreenState();
}

class _DeckScreenState extends State<DeckScreen> {
  final session = DeckSession();
  final hosts = <Uri>[];
  final pager = PageController(keepPage: false);
  static const storage = MethodChannel('smaho_deck/paired_hosts');
  int active = 0, selectedPage = 0, revision = 0;
  double drag = 0;

  @override
  void initState() {
    super.initState();
    restore();
  }

  Future<void> restore() async {
    final version = revision;
    try {
      final raw = await storage.invokeMethod<String>('read');
      if (!mounted || version != revision || raw == null) return;
      final data = jsonDecode(raw);
      if (data is! Map || data['hosts'] is! List) return;
      for (final entry in (data['hosts'] as List).whereType<String>()) {
        final uri = Uri.tryParse(entry);
        if (uri != null &&
            uri.scheme == 'ws' &&
            uri.host.isNotEmpty &&
            uri.queryParameters.containsKey('token')) {
          hosts.add(uri);
        }
      }
      if (hosts.isNotEmpty) {
        await selectHost(
          (data['active'] is int ? data['active'] as int : 0).clamp(
            0,
            hosts.length - 1,
          ),
          persist: false,
        );
      }
    } on FormatException {
      return;
    } on PlatformException {
      return;
    }
  }

  Future<void> selectHost(int index, {bool persist = true}) async {
    revision++;
    setState(() {
      active = index;
      selectedPage = 0;
    });
    if (pager.hasClients) pager.jumpToPage(0);
    final connection = session.connect(hosts[index]);
    if (persist) {
      try {
        await storage.invokeMethod<void>(
          'write',
          jsonEncode({
            'hosts': hosts.map((h) => h.toString()).toList(),
            'active': index,
          }),
        );
      } on PlatformException {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('このPCを端末に保存できませんでした')));
        }
      }
    }
    await connection;
  }

  Future<void> pair() async {
    final uri = await Navigator.of(context)
        .push<Uri>(MaterialPageRoute(builder: (_) => const PairScreen()));
    if (uri == null || !mounted) return;
    var i = hosts.indexWhere((h) => h.authority == uri.authority);
    if (i < 0) {
      i = hosts.length;
      hosts.add(uri);
    } else {
      hosts[i] = uri;
    }
    await selectHost(i);
  }

  @override
  void dispose() {
    pager.dispose();
    session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: session,
    builder: (context, _) {
      final pages = session.pages;
      final index = pages.isEmpty ? 0 : selectedPage.clamp(0, pages.length - 1);
      return Scaffold(
        backgroundColor: const Color(0xff0e171d),
        body: SafeArea(
          child: Column(
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragStart: (_) => drag = 0,
                onHorizontalDragUpdate: (e) => drag += e.delta.dx,
                onHorizontalDragEnd: (e) {
                  final speed = e.primaryVelocity ?? 0;
                  if (hosts.length < 2 ||
                      (drag.abs() < 30 && speed.abs() < 350)) {
                    return;
                  }
                  final dx = drag.abs() >= 30 ? drag : speed;
                  selectHost((active + (dx < 0 ? 1 : -1)) % hosts.length);
                },
                child: SizedBox(
                  height: 48,
                  child: Row(
                    children: [
                      const SizedBox(width: 12),
                      Icon(
                        Icons.computer,
                        size: 20,
                        color: session.ready ? const Color(0xff66e3bb) : null,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          hosts.isEmpty
                              ? 'Smaho Deck'
                              : '${hosts[active].authority}  ${active + 1}/${hosts.length}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (pages.isNotEmpty)
                        PopupMenuButton<int>(
                          onSelected: (i) => pager.animateToPage(
                            i,
                            duration: const Duration(milliseconds: 200),
                            curve: Curves.easeOut,
                          ),
                          itemBuilder: (_) => [
                            for (var i = 0; i < pages.length; i++)
                              PopupMenuItem(
                                value: i,
                                child: Text(pages[i].name),
                              ),
                          ],
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth:
                                    MediaQuery.sizeOf(context).width * .35,
                              ),
                              child: Text(
                                '${pages[index].name} ▾',
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                              ),
                            ),
                          ),
                        ),
                      IconButton(
                        tooltip: 'PCのQRを読む',
                        onPressed: pair,
                        icon: const Icon(Icons.qr_code_scanner),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: session.ready && pages.isNotEmpty
                    ? PageView.builder(
                        controller: pager,
                        itemCount: pages.length,
                        onPageChanged: (i) => setState(() => selectedPage = i),
                        itemBuilder: (_, i) {
                          final keys = pages[i].keys;
                          return LayoutBuilder(
                            builder: (_, box) {
                              final rows = math.max(
                                session.rows,
                                (keys.length / session.cols).ceil(),
                              );
                              final size = math.min(
                                box.maxWidth / session.cols,
                                box.maxHeight / rows,
                              );
                              return Column(
                                children: [
                                  for (var r = 0; r < rows; r++)
                                    Expanded(
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          for (var c = 0; c < session.cols; c++)
                                            Expanded(
                                              child:
                                                  r * session.cols + c <
                                                      keys.length
                                                  ? DeckTile(
                                                      button:
                                                          keys[r *
                                                                  session.cols +
                                                              c],
                                                      size: size,
                                                      metric:
                                                          session
                                                              .metrics[keys[r *
                                                                      session
                                                                          .cols +
                                                                  c]
                                                              .metric],
                                                      press: session.press,
                                                    )
                                                  : const SizedBox.expand(),
                                            ),
                                        ],
                                      ),
                                    ),
                                ],
                              );
                            },
                          );
                        },
                      )
                    : Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(session.status),
                            if (hosts.isEmpty)
                              FilledButton(
                                onPressed: pair,
                                child: const Text('WindowsのQRで接続'),
                              ),
                            if (session.canRetry)
                              OutlinedButton(
                                onPressed: () =>
                                    selectHost(active, persist: false),
                                child: const Text('再接続'),
                              ),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class DeckTile extends StatelessWidget {
  final DeckKey button;
  final double size;
  final int? metric;
  final ValueChanged<String> press;
  const DeckTile({
    super.key,
    required this.button,
    required this.size,
    this.metric,
    required this.press,
  });
  Widget artwork({BoxFit fit = BoxFit.contain}) {
    if (button.icon.startsWith('data:image/') &&
        button.icon.contains(';base64,')) {
      try {
        final bytes = base64Decode(button.icon.split(',').last);
        if (button.icon.startsWith('data:image/svg+xml')) {
          return SvgPicture.memory(bytes, fit: fit);
        }
        return Image.memory(
          bytes,
          fit: fit,
          errorBuilder: (_, e, st) => const Icon(Icons.apps),
        );
      } on FormatException {
        return const Icon(Icons.apps);
      }
    }
    if (button.svg.isNotEmpty) {
      return SvgPicture.string(
        button.svg,
        colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
      );
    }
    return Icon(
      button.monitor ? Icons.insights : Icons.apps,
      color: Colors.white,
    );
  }

  @override
  Widget build(BuildContext context) {
    final hex = button.color.replaceFirst('#', '');
    final rgb = hex.length == 6 ? int.tryParse(hex, radix: 16) : null;
    final color = Color(0xff000000 | (rgb ?? 0x284854));
    return Material(
      color: color,
      shape: const RoundedRectangleBorder(
        side: BorderSide(color: Color(0x24000000), width: 0.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: button.monitor || button.id.isEmpty
            ? null
            : () {
                HapticFeedback.selectionClick();
                press(button.id);
              },
        child:
            button.icon.startsWith('data:image/') &&
                ['cover', 'contain', 'fill'].contains(button.sizing)
            ? Stack(
                fit: StackFit.expand,
                children: [
                  artwork(
                    fit: button.sizing == 'cover'
                        ? BoxFit.cover
                        : button.sizing == 'fill'
                        ? BoxFit.fill
                        : BoxFit.contain,
                  ),
                  Center(child: Text(button.label)),
                ],
              )
            : Padding(
                padding: const EdgeInsets.all(3),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox.square(
                        dimension: (size * .40).clamp(12, 48).toDouble(),
                        child: artwork(),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        button.monitor
                            ? '${button.label}\n${metric ?? "--"}%'
                            : button.label,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

class PairScreen extends StatefulWidget {
  const PairScreen({super.key});

  @override
  State<PairScreen> createState() => _PairScreenState();
}

class _PairScreenState extends State<PairScreen> {
  bool accepted = false;
  String hint = 'WindowsアプリのAPK接続用QRを枠内に映してください。';

  void onDetect(BarcodeCapture capture) {
    if (accepted || !mounted) return;
    for (final barcode in capture.barcodes) {
      final text = barcode.rawValue;
      if (text == null) continue;
      try {
        final endpoint = pairingEndpoint(text);
        accepted = true;
        Navigator.of(context).pop(endpoint);
        return;
      } on FormatException catch (e) {
        setState(() => hint = e.message);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('PCを接続')),
    body: SafeArea(
      child: Column(
        children: [
          Expanded(child: MobileScanner(onDetect: onDetect)),
          Padding(padding: const EdgeInsets.all(16), child: Text(hint)),
        ],
      ),
    ),
  );
}
