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
  MediaKit.ensureInitialized();
  await Firebase.initializeApp(
    options: const FirebaseOptions(
      apiKey: 'AIzaSyAGglKs40LfyEp6ZXdo_2E3ws6vv82ueWE',
      appId: '1:821095843200:android:2acd62b54a10e4f1612d65',
      messagingSenderId: '821095843200',
      projectId: 'animebot-uz',
      storageBucket: 'animebot-uz.firebasestorage.app',
    ),
  );
  // Litsenziya: release'da Play Integrity, debug'da konsolga yoziladigan debug token
  await FirebaseAppCheck.instance.activate(
    // debug token: --dart-define=APPCHECK_DEBUG_TOKEN=... (Firebase Console > App Check'da ro'yxatdan o'tkaziladi)
    providerAndroid: kDebugMode
        ? AndroidDebugProvider(debugToken: _debugToken.isEmpty ? null : _debugToken)
        : const AndroidPlayIntegrityProvider(),
  );
  MobileAds.instance.initialize(); // kutmaymiz: ilova ochilishini sekinlashtirmasin
  runApp(const AnimeApp());
}

class AnimeApp extends StatelessWidget {
  const AnimeApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'AnimeUZ',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: const RootShell(),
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
