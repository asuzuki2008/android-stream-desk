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
                if (pages.length > 1)
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (var i = 0; i < pages.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(pages[i].name),
                              selected: i == index,
                              onSelected: (_) =>
                                  setState(() => selectedPage = i),
                            ),
                          ),
                      ],
                    ),
                  ),
                if (session.ready && keys.isEmpty)
                  const Text('Windows側でボタンを登録してください。'),
                Expanded(
                  child: GridView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 220,
                          mainAxisExtent: 88,
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                        ),
                    itemCount: keys.length,
                    itemBuilder: (_, i) => FilledButton.tonal(
                      style: FilledButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        session.press(keys[i].id);
                      },
                      child: Text(
                        keys[i].label,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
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
