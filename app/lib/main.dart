import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';

import 'ad_banner.dart';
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
        appId: '1:821095843200:android:2acd62b54a10e4f1612d65',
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
  try {
    MobileAds.instance.initialize(); // kutmaymiz: ilova ochilishini sekinlashtirmasin
  } catch (_) {}
  runApp(AnimeApp(initError: initError));
}

class AnimeApp extends StatelessWidget {
  final String? initError;
  const AnimeApp({super.key, this.initError});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'AnimeUZ',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: initError == null ? const RootShell() : _InitError(initError!),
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
              SelectableText(error, textAlign: TextAlign.center, style: const TextStyle(color: muted)),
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
