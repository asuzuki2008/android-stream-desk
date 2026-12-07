import 'deck_design.dart';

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
    session.onProfile = (id, name, color) {
      final uri = hosts[active];
      final updated = uri.replace(
        queryParameters: {
          ...uri.queryParameters,
          'pcId': id,
          'name': name,
          'color': color,
        },
      );
      if (updated == uri) return;
      hosts[active] = updated;
      saveHosts();
    };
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
    if (persist) await saveHosts();
    await connection;
  }

  Future<void> saveHosts() async {
    try {
      await storage.invokeMethod<void>(
        'write',
        jsonEncode({
          'hosts': hosts.map((h) => h.toString()).toList(),
          'active': active,
        }),
      );
    } on PlatformException {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('このPCを端末に保存できませんでした')));
      }
    }
  }

  Future<void> pair() async {
    final uri = await Navigator.of(context)
        .push<Uri>(MaterialPageRoute(builder: (_) => const PairScreen()));
    if (uri == null || !mounted) return;
    final id = uri.queryParameters['pcId'];
    var i = hosts.indexWhere(
      (h) => id != null && h.queryParameters['pcId'] == id,
    );
    if (i < 0) {
      i = hosts.indexWhere(
        (h) =>
            h.authority == uri.authority &&
            (id == null || h.queryParameters['pcId'] == null),
      );
    }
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

  void startDrag(DragStartDetails _) => drag = 0;
  void updateDrag(DragUpdateDetails e) => drag += e.primaryDelta ?? 0;
  void endDrag(DragEndDetails e) {
    final speed = e.primaryVelocity ?? 0;
    if (hosts.length < 2 || (drag.abs() < 30 && speed.abs() < 350)) return;
    final distance = drag.abs() >= 30 ? drag : speed;
    selectHost((active + (distance < 0 ? 1 : -1)) % hosts.length);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: session,
    builder: (context, _) {
      final sideRail =
          MediaQuery.orientationOf(context) == Orientation.landscape;
      final profile = hosts.isEmpty ? null : hosts[active].queryParameters;
      final color = int.tryParse(
        (profile?['color'] ?? '').replaceFirst('#', ''),
        radix: 16,
      );
      final railColor = color == null
          ? const Color(0xff0e171d)
          : Color(0xff000000 | color);
      final railText = railColor.computeLuminance() > .179
          ? Colors.black
          : Colors.white;
      final pages = session.pages;
      final index = pages.isEmpty ? 0 : selectedPage.clamp(0, pages.length - 1);
      return Scaffold(
        backgroundColor: const Color(0xff0e171d),
        body: SafeArea(
          child: Flex(
            direction: sideRail ? Axis.horizontal : Axis.vertical,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragStart: sideRail ? null : startDrag,
                onHorizontalDragUpdate: sideRail ? null : updateDrag,
                onHorizontalDragEnd: sideRail ? null : endDrag,
                onVerticalDragStart: sideRail ? startDrag : null,
                onVerticalDragUpdate: sideRail ? updateDrag : null,
                onVerticalDragEnd: sideRail ? endDrag : null,
                child: Container(
                  color: railColor,
                  height: sideRail ? null : 48,
                  width: sideRail ? 48 : null,
                  child: Flex(
                    direction: sideRail ? Axis.vertical : Axis.horizontal,
                    children: [
                      SizedBox(
                        width: sideRail ? 0 : 12,
                        height: sideRail ? 12 : 0,
                      ),
                      Expanded(
                        child: RotatedBox(
                          quarterTurns: sideRail ? 3 : 0,
                          child: Center(
                            child: Text(
                              hosts.isEmpty
                                  ? 'Smaho Deck'
                                  : '${profile?['name'] ?? '登録済みPC'}  ${active + 1}/${hosts.length}',
                              style: TextStyle(color: railText),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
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
                            padding: EdgeInsets.symmetric(
                              horizontal: sideRail ? 2 : 8,
                              vertical: sideRail ? 10 : 0,
                            ),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth:
                                    MediaQuery.sizeOf(context).width * .35,
                              ),
                              child: Text(
                                sideRail
                                    ? '${index + 1}/${pages.length}'
                                    : '${pages[index].name} ▾',
                                style: TextStyle(color: railText),
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                              ),
                            ),
                          ),
                        ),
                      IconButton(
                        tooltip: 'PCのQRを読む',
                        color: railText,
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
                                                      design: session.design,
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

class DeckTile extends StatefulWidget {
  final DeckDesign design;
  final DeckKey button;
  final double size;
  final int? metric;
  final ValueChanged<String> press;
  const DeckTile({
    super.key,
    required this.button,
    required this.design,
    required this.size,
    this.metric,
    required this.press,
  });
  @override
  State<DeckTile> createState() => _DeckTileState();
}

class _DeckTileState extends State<DeckTile> {
  bool pressed = false;
  DeckKey get button => widget.button;
  String? cachedIcon;
  Uint8List? cachedBytes;
  Widget artwork({BoxFit fit = BoxFit.contain, Color tint = Colors.white}) {
    if (button.icon.startsWith('data:image/') &&
        button.icon.contains(';base64,')) {
      try {
        if (cachedIcon != button.icon) {
          cachedBytes = base64Decode(button.icon.split(',').last);
          cachedIcon = button.icon;
        }
        final bytes = cachedBytes!;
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
        colorFilter: ColorFilter.mode(tint, BlendMode.srcIn),
      );
    }
    return Icon(button.monitor ? Icons.insights : Icons.apps, color: tint);
  }

  @override
  Widget build(BuildContext context) {
    final hex = button.color.replaceFirst('#', '');
    final rgb = hex.length == 6 ? int.tryParse(hex, radix: 16) : null;
    final color = Color(0xff000000 | (rgb ?? 0x284854));
    final design = widget.design;
    final neon = design.surface == 'neon';
    final raised = design.surface == 'raised';
    final tint = neon
        ? HSLColor.fromColor(color)
              .withLightness(.68)
              .withSaturation(.85)
              .toColor()
        : Colors.white;
    final corners = BorderRadius.circular(design.radius);
    return Padding(
      padding: EdgeInsets.all(design.gap / 2),
      child: Transform.translate(
        offset: Offset(0, raised && pressed ? 2 : 0),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: neon ? const Color(0xff101923) : color,
            borderRadius: corners,
            gradient: raised
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color.alphaBlend(const Color(0x32ffffff), color),
                      color,
                      Color.alphaBlend(const Color(0x44000000), color),
                    ],
                  )
                : null,
            border: raised
                ? Border.all(color: pressed ? Colors.black38 : Colors.white38)
                : Border.all(
                    color: neon ? tint : const Color(0x24000000),
                    width: neon ? 1 : .5,
                  ),
            boxShadow: neon
                ? [BoxShadow(color: tint.withAlpha(90), blurRadius: 4)]
                : raised && !pressed
                ? [
                    const BoxShadow(
                      color: Colors.black54,
                      offset: Offset(0, 3),
                      blurRadius: 1,
                    ),
                  ]
                : null,
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: corners,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onHighlightChanged: raised
                  ? (value) => setState(() => pressed = value)
                  : null,
              onTap: button.monitor || button.id.isEmpty
                  ? null
                  : () {
                      HapticFeedback.selectionClick();
                      widget.press(button.id);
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
                              dimension: (widget.size * .40)
                                  .clamp(12, 48)
                                  .toDouble(),
                              child: artwork(tint: tint),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              button.monitor
                                  ? '${button.label}\n${widget.metric ?? "--"}%'
                                  : button.label,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: tint,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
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
