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
  int selectedPage = 0;

  Future<void> pair() async {
    final endpoint = await Navigator.of(context)
        .push<Uri>(MaterialPageRoute(builder: (_) => const PairScreen()));
    if (endpoint == null || !mounted) return;
    selectedPage = 0;
    await session.connect(endpoint);
  }

  @override
  void dispose() {
    session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: session,
    builder: (context, _) {
      final pages = session.pages;
      final index = pages.isEmpty ? 0 : selectedPage.clamp(0, pages.length - 1);
      final keys = pages.isEmpty ? <DeckKey>[] : pages[index].keys;
      if (session.ready) {
        return Scaffold(
          backgroundColor: const Color(0xff0e171d),
          body: SafeArea(
            child: Column(
              children: [
                SizedBox(
                  height: 38,
                  child: Row(
                    children: [
                      const SizedBox(width: 10),
                      const Icon(
                        Icons.circle,
                        size: 8,
                        color: Color(0xff66e3bb),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          session.status,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const Spacer(),
                      if (pages.length > 1)
                        PopupMenuButton<int>(
                          initialValue: index,
                          onSelected: (i) => setState(() => selectedPage = i),
                          itemBuilder: (_) => [
                            for (var i = 0; i < pages.length; i++)
                              PopupMenuItem(
                                value: i,
                                child: Text(pages[i].name),
                              ),
                          ],
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Text('${pages[index].name} ▾'),
                          ),
                        ),
                      IconButton(
                        tooltip: 'PCのQRを読む',
                        onPressed: pair,
                        icon: const Icon(Icons.qr_code_scanner, size: 18),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (_, box) {
                      final rows = math.max(
                        session.rows,
                        (keys.length / session.cols).ceil(),
                      );
                      final w = box.maxWidth / session.cols,
                          h = box.maxHeight / rows;
                      return Column(
                        children: [
                          for (var r = 0; r < rows; r++)
                            Expanded(
                              child: Row(
                                children: [
                                  for (var c = 0; c < session.cols; c++)
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.all(2),
                                        child:
                                            r * session.cols + c >= keys.length
                                            ? const SizedBox()
                                            : DeckTile(
                                                button:
                                                    keys[r * session.cols + c],
                                                size: math.min(w, h),
                                                press: session.press,
                                              ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      }
      return Scaffold(
        appBar: AppBar(
          title: const Text('Smaho Deck'),
          actions: [
            IconButton(
              onPressed: pair,
              tooltip: 'PCのQRを読む',
              icon: const Icon(Icons.qr_code_scanner),
            ),
          ],
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  session.host ?? 'Windows PC',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                Text(session.status, semanticsLabel: '接続状態 ${session.status}'),
                const SizedBox(height: 16),
                if (session.host == null)
                  FilledButton(
                    onPressed: pair,
                    child: const Text('WindowsのQRで接続'),
                  ),
                if (session.canRetry)
                  OutlinedButton(
                    onPressed: () => session.connect(),
                    child: const Text('再接続'),
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class DeckTile extends StatelessWidget {
  final DeckKey button;
  final double size;
  final ValueChanged<String> press;
  const DeckTile({
    super.key,
    required this.button,
    required this.size,
    required this.press,
  });
  Widget artwork() {
    if (button.icon.startsWith('data:image/') &&
        button.icon.contains(';base64,')) {
      try {
        final bytes = base64Decode(button.icon.split(',').last);
        if (button.icon.startsWith('data:image/svg+xml')) {
          return SvgPicture.memory(bytes);
        }
        return Image.memory(
          bytes,
          fit: BoxFit.contain,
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
    final color = Color.alphaBlend(
      const Color(0x44000000),
      Color(0xff000000 | (rgb ?? 0x284854)),
    );
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: button.monitor || button.id.isEmpty
            ? null
            : () {
                HapticFeedback.selectionClick();
                press(button.id);
              },
        child: Padding(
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
                  button.label,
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
