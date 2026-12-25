import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../services/ad_service.dart';

class AdBanner extends StatefulWidget {
  const AdBanner({super.key, required this.position});

  final String position;

  @override
  State<AdBanner> createState() => _AdBannerState();
}

class _AdBannerState extends State<AdBanner> {
  BannerAd? _bannerAd;
  bool _isLoaded = false;
  int _retryAttempts = 0;
  Timer? _retryTimer;

  @override
  void initState() {
    super.initState();
    AdService.adsInitializedNotifier.addListener(_onAdsInitialized);
    if (!AdService.isAdFreeToday && AdService.adsInitializedNotifier.value) {
      _loadAd();
    }
  }

  void _onAdsInitialized() {
    if (AdService.adsInitializedNotifier.value && !_isLoaded && _bannerAd == null) {
      _loadAd();
    }
  }

  void _loadAd() {
    if (kIsWeb || !mounted || AdService.isAdFreeToday) return;
    const topId = String.fromEnvironment('ADMOB_BANNER_ID');
    const bottomId = String.fromEnvironment('ADMOB_BANNER_BOTTOM_ID');
    final rawId = widget.position == 'Top Ad'
        ? topId
        : (bottomId.isNotEmpty ? bottomId : topId);
    final adUnitId = kDebugMode
        ? 'ca-app-pub-3940256099942544/6300978111'
        : rawId;
    if (!AdService.isValidAdUnitId(adUnitId)) return;

    _bannerAd?.dispose();
    _bannerAd = BannerAd(
      adUnitId: adUnitId,
      request: const AdRequest(),
      size: AdSize.banner,
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          debugPrint('Ad loaded: ${widget.position}');
          _retryAttempts = 0;
          if (mounted) {
            setState(() => _isLoaded = true);
          }
        },
        onAdFailedToLoad: (ad, err) {
          debugPrint('Ad failed to load (${widget.position}): ${err.message} (code: ${err.code})');
          ad.dispose();
          _bannerAd = null;
          if (_retryAttempts < 4 && mounted && !AdService.isAdFreeToday) {
            final delaySec = 3 * (1 << _retryAttempts);
            _retryAttempts++;
            _retryTimer?.cancel();
            _retryTimer = Timer(Duration(seconds: delaySec), _loadAd);
          } else {
            AdService.markNoFillTodayAndNotify(adUnitId);
          }
        },
      ),
    )..load();
  }

  @override
  void dispose() {
    AdService.adsInitializedNotifier.removeListener(_onAdsInitialized);
    _retryTimer?.cancel();
    _bannerAd?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: AdService.adFreeTodayNotifier,
      builder: (context, isAdFree, _) {
        if (isAdFree) {
          return const SizedBox.shrink();
        }
        if (_isLoaded && _bannerAd != null) {
          return Container(
            width: _bannerAd!.size.width.toDouble(),
            height: _bannerAd!.size.height.toDouble(),
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: AdWidget(ad: _bannerAd!),
          );
        }
        return const SizedBox.shrink();
      },
    );
  }
}
