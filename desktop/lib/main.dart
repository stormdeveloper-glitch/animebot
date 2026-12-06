import 'package:flutter/gestures.dart' show PointerDeviceKind, kBackMouseButton;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';

import 'account.dart';
import 'screens/ai_chat.dart';
import 'screens/catalog.dart';
import 'screens/edits.dart';
import 'screens/home.dart';
import 'screens/more.dart';
import 'theme.dart';

/// AnimeUZ — kompyuter (Windows) versiyasi. Android ilovasidan (app/) nusxa:
/// Firebase, push va reklama yo'q, ma'lumot saytning ochiq API'sidan olinadi (api.dart).
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  await loadThemeMode().catchError((_) {});
  await Account.init().catchError((_) {}); // akkaunt sinxroni (sevimlilar, tarix)
  runApp(const AnimeApp());
}

final _navigator = GlobalKey<NavigatorState>();

class AnimeApp extends StatefulWidget {
  const AnimeApp({super.key});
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

  // "Tizim" tanlanganda Windows mavzusi o'zgarsa getter ranglar ham yangilansin
  @override
  void didChangePlatformBrightness() {
    if (themeMode.value == ThemeMode.system) rebuildAll();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: themeMode,
        builder: (_, mode, _) => MaterialApp(
          title: 'AnimeUZ',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(light: true),
          darkTheme: buildTheme(),
          themeMode: mode,
          navigatorKey: _navigator,
          // Gorizontal ro'yxatlarni (karusel, "o'xshashlar") sichqoncha bilan tortib aylantirish mumkin bo'lsin
          scrollBehavior: const MaterialScrollBehavior().copyWith(dragDevices: PointerDeviceKind.values.toSet()),
          // Esc yoki sichqonchaning "orqa" tugmasi — oldingi sahifa (kompyuterda telefon "orqa" tugmasi yo'q)
          builder: (context, child) => CallbackShortcuts(
            bindings: {const SingleActivator(LogicalKeyboardKey.escape): () => _navigator.currentState?.maybePop()},
            child: Listener(
              onPointerDown: (e) {
                if (e.buttons == kBackMouseButton) _navigator.currentState?.maybePop();
              },
              child: child!,
            ),
          ),
          home: const RootShell(),
        ),
      );
}

/// Chap menyu (NavigationRail): har bo'lim o'z holatini saqlaydi (IndexedStack).
/// Keng oynada yozuvlari bilan, torroq oynada belgi + qisqa yozuv.
class RootShell extends StatefulWidget {
  const RootShell({super.key});
  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  int _tab = 0;
  final _catalog = GlobalKey<CatalogScreenState>();

  static const _items = [
    (Icons.home_outlined, Icons.home_rounded, 'Bosh sahifa'),
    (Icons.grid_view_outlined, Icons.grid_view_rounded, 'Katalog'),
    (Icons.movie_creation_outlined, Icons.movie_creation_rounded, 'Edits'),
    (Icons.auto_awesome_outlined, Icons.auto_awesome_rounded, 'AI'),
    (Icons.menu_rounded, Icons.menu_open_rounded, "Ko'proq"),
  ];
  static const _digits = [
    LogicalKeyboardKey.digit1,
    LogicalKeyboardKey.digit2,
    LogicalKeyboardKey.digit3,
    LogicalKeyboardKey.digit4,
    LogicalKeyboardKey.digit5,
  ];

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
    final wide = MediaQuery.sizeOf(context).width >= 1100;
    return CallbackShortcuts(
      // Ctrl+1..5 — bo'limlar orasida o'tish
      bindings: {
        for (var i = 0; i < _items.length; i++)
          SingleActivator(_digits[i], control: true): () => setState(() => _tab = i),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          body: Row(children: [
            NavigationRail(
              extended: wide,
              minExtendedWidth: 200,
              selectedIndex: _tab,
              onDestinationSelected: (i) => setState(() => _tab = i),
              labelType: wide ? NavigationRailLabelType.none : NavigationRailLabelType.all,
              leading: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.asset('assets/icon.jpg', width: wide ? 56 : 40, height: wide ? 56 : 40),
                ),
              ),
              destinations: [
                for (final (icon, selected, label) in _items)
                  NavigationRailDestination(icon: Icon(icon), selectedIcon: Icon(selected), label: Text(label)),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(
              child: IndexedStack(index: _tab, children: [
                for (var i = 0; i < pages.length; i++)
                  AnimatedOpacity(
                    opacity: i == _tab ? 1 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: pages[i],
                  ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
