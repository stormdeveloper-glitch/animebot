import 'dart:async';

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';

import 'ad_banner.dart';
import 'push.dart';
import 'account.dart';
import 'screens/ai_chat.dart';
import 'screens/catalog.dart';
import 'screens/edits.dart';
import 'screens/home.dart';
import 'screens/more.dart';
import 'theme.dart';

const _debugToken = String.fromEnvironment('APPCHECK_DEBUG_TOKEN');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Ishga tushishdagi xato ilovani qora ekranda qoldirmasin: xato matni ekranda ko'rsatiladi
  String? initError;
  try {
    MediaKit.ensureInitialized();
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: 'AIzaSyAGglKs40LfyEp6ZXdo_2E3ws6vv82ueWE',
        appId: '1:821095843200:android:2b396fe28a14efbd612d65',
        messagingSenderId: '821095843200',
        projectId: 'animebot-uz',
        storageBucket: 'animebot-uz.firebasestorage.app',
      ),
    ).timeout(const Duration(seconds: 10));
    // Litsenziya: release'da Play Integrity, debug'da token (--dart-define=APPCHECK_DEBUG_TOKEN, Firebase Console > App Check)
    await FirebaseAppCheck.instance
        .activate(
          providerAndroid: kDebugMode
              ? AndroidDebugProvider(debugToken: _debugToken.isEmpty ? null : _debugToken)
              : const AndroidPlayIntegrityProvider(),
        )
        .timeout(const Duration(seconds: 10));
  } catch (e) {
    initError = '$e';
  }
  await loadThemeMode().catchError((_) {});
  await Account.init().catchError((_) {}); // akkaunt sinxroni (sevimlilar, tarix)
  runApp(AnimeApp(initError: initError));
  unawaited(adsAllowed); // rozilik + MobileAds init; kutmaymiz: ilova ochilishini sekinlashtirmasin
  if (initError == null) unawaited(Push.init().catchError((_) {}));
}

class AnimeApp extends StatefulWidget {
  final String? initError;
  const AnimeApp({super.key, this.initError});
  @override
  State<AnimeApp> createState() => _AnimeAppState();
}

class _AnimeAppState extends State<AnimeApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // "Tizim" tanlanganda telefon mavzusi o'zgarsa getter ranglar ham yangilansin
  @override
  void didChangePlatformBrightness() {
    if (themeMode.value == ThemeMode.system) rebuildAll();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: themeMode,
        builder: (_, mode, _) => MaterialApp(
          title: 'AnimeUZ',
          navigatorKey: Push.navigatorKey,
          initialRoute: '/', // havola yo'li (/poster/12) nomli route emas, uni Push ochadi
          debugShowCheckedModeBanner: false,
          theme: buildTheme(light: true),
          darkTheme: buildTheme(),
          themeMode: mode,
          home: widget.initError == null ? const RootShell() : _InitError(widget.initError!),
        ),
      );
}

class _InitError extends StatelessWidget {
  final String error;
  const _InitError(this.error);
  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.error_outline_rounded, size: 48, color: accent),
              const SizedBox(height: 12),
              const Text('Ishga tushishda xato', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              SelectableText(error, textAlign: TextAlign.center, style: TextStyle(color: muted)),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () =>
                    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const RootShell())),
                child: const Text('Baribir davom etish'),
              ),
            ]),
          ),
        ),
      );
}

/// Pastki menyu: har tab o'z holatini saqlaydi (IndexedStack).
class RootShell extends StatefulWidget {
  const RootShell({super.key});
  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  int _tab = 0;
  final _catalog = GlobalKey<CatalogScreenState>();

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(onSeeAll: (f) {
        setState(() => _tab = 1);
        WidgetsBinding.instance.addPostFrameCallback((_) => _catalog.currentState?.setFilter(f));
      }),
      CatalogScreen(key: _catalog),
      const EditsScreen(),
      const AiChatScreen(),
      const MoreScreen(),
    ];
    return Scaffold(
      body: IndexedStack(index: _tab, children: [
        for (var i = 0; i < pages.length; i++)
          AnimatedOpacity(
            opacity: i == _tab ? 1 : 0,
            duration: const Duration(milliseconds: 250),
            child: pages[i],
          ),
      ]),
      bottomNavigationBar: Column(mainAxisSize: MainAxisSize.min, children: [
        const AdBanner(),
        NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Bosh sahifa'),
            NavigationDestination(icon: Icon(Icons.grid_view_outlined), selectedIcon: Icon(Icons.grid_view_rounded), label: 'Katalog'),
            NavigationDestination(
                icon: Icon(Icons.movie_creation_outlined), selectedIcon: Icon(Icons.movie_creation_rounded), label: 'Edits'),
            NavigationDestination(
                icon: Icon(Icons.auto_awesome_outlined), selectedIcon: Icon(Icons.auto_awesome_rounded), label: 'AI'),
            NavigationDestination(icon: Icon(Icons.menu_rounded), selectedIcon: Icon(Icons.menu_open_rounded), label: "Ko'proq"),
          ],
        ),
      ]),
    );
  }
}
