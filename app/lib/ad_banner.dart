import 'dart:async';

import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:material_ui/material_ui.dart';

/// Banner reklama unit ID: --dart-define=ADMOB_BANNER_ID=... bilan almashtirsa bo'ladi.
/// Release: AnimeUZ Banner; debug/profile: Google test ID (o'z reklamasini bosish AdMob siyosatiga zid).
const _bannerId = String.fromEnvironment('ADMOB_BANNER_ID',
    defaultValue: kReleaseMode ? 'ca-app-pub-8976158462720093/3458069596' : 'ca-app-pub-3940256099942544/6300978111');

/// UMP (Google EU User Consent Policy): kerak bo'lsa rozilik oynasi chiqadi, reklama faqat ruxsat bo'lsa yuklanadi.
/// Birinchi murojaatda bir marta ishga tushadi (main() runApp'dan keyin chaqiradi).
final Future<bool> adsAllowed = _initAds();

Future<bool> _initAds() async {
  try {
    final done = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () => ConsentForm.loadAndShowConsentFormIfRequired((_) => done.complete()),
      (_) => done.complete(), // tarmoq xatosi: oldingi rozilik holati bilan davom etamiz
    );
    await done.future.timeout(const Duration(seconds: 20), onTimeout: () {});
    if (!await ConsentInformation.instance.canRequestAds()) return false;
    await MobileAds.instance.initialize();
    return true;
  } catch (_) {
    return false;
  }
}

/// Sozlamalarda "Reklama maxfiyligi" tugmasi faqat UMP talab qilganda (EEA/UK) ko'rinadi.
Future<bool> privacyOptionsRequired() async {
  await adsAllowed;
  return await ConsentInformation.instance.getPrivacyOptionsRequirementStatus() ==
      PrivacyOptionsRequirementStatus.required;
}

/// Ekran pastidagi moslashuvchan banner. Reklama yuklanmasa joy egallamaydi.
class AdBanner extends StatefulWidget {
  const AdBanner({super.key});
  @override
  State<AdBanner> createState() => _AdBannerState();
}

class _AdBannerState extends State<AdBanner> {
  BannerAd? _ad;
  bool _loaded = false, _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true; // await davomida qayta chaqirilsa ikki marta yuklamasin
      _load();
    }
  }

  Future<void> _load() async {
    if (!await adsAllowed || !mounted) return;
    final size = await AdSize.getLargeAnchoredAdaptiveBannerAdSize(
        MediaQuery.sizeOf(context).width.truncate());
    if (size == null || !mounted) return;
    _ad = BannerAd(
      adUnitId: _bannerId,
      size: size,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) => mounted ? setState(() => _loaded = true) : null,
        onAdFailedToLoad: (ad, _) => ad.dispose(),
      ),
    )..load();
  }

  @override
  void dispose() {
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    if (!_loaded || ad == null) return const SizedBox.shrink();
    return SafeArea(
      top: false,
      child: SizedBox(width: ad.size.width.toDouble(), height: ad.size.height.toDouble(), child: AdWidget(ad: ad)),
    );
  }
}
