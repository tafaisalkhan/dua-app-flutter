import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../components/no_ads_popup.dart';
import 'support_service.dart';

class AdService {
  static InterstitialAd? _interstitialAd;
  static RewardedAd? _rewardedAd;
  static bool _isAdLoading = false;
  static bool _isRewardedLoading = false;
  static bool _initialized = false;
  static int _navigationCount = 0;
  static int _interstitialBackoffAttempts = 0;
  static int _rewardedBackoffAttempts = 0;
  static Timer? _interstitialRetryTimer;
  static Timer? _rewardedRetryTimer;

  static const bool adsPausedForSuspension = false;
  static const int streakRewardDays = 4;
  static const int _minInterstitialCooldownSec = 120;
  static const int _sessionWarmupSec = 60;
  static const int _postRewardedCooldownSec = 90;
  static const int _maxInterstitialsPerHour = 10;
  static const int _maxBackoffAttempts = 6;

  static const String _prefLastOpenDate = 'ad_streak_last_open_date';
  static const String _prefStreakDays = 'ad_streak_days';
  static const String _prefAdFreeUntilUnix = 'ad_free_until_unix';
  static const String _prefPendingStreakNotice = 'pending_streak_ad_free_notice';
  static const String _prefAdsRemoved = 'ads_removed_permanently';
  static const String _prefLastInterstitialUnix = 'ads_last_interstitial_unix';
  static const String _prefLastRewardedUnix = 'ads_last_rewarded_unix';
  static const String _prefHourlyTimestamps = 'ads_hourly_interstitial_timestamps';

  static int _streakDays = 0;
  static int _adFreeUntilUnix = 0;
  static bool _pendingStreakNotice = false;
  static String _lastOpenDate = '';
  static bool _noFillThisLaunch = false;
  static bool _dialogCurrentlyVisible = false;
  static bool _popupShownThisLaunch = false;
  static bool _adsRemoved = false;

  static final int _sessionStartUnix =
      DateTime.now().millisecondsSinceEpoch ~/ 1000;
  static int _lastInterstitialUnix = 0;
  static int _lastRewardedUnix = 0;
  static List<int> _hourlyInterstitialTimestamps = <int>[];

  static final ValueNotifier<bool> adFreeTodayNotifier =
      ValueNotifier<bool>(false);
  static final ValueNotifier<bool> rewardedReadyNotifier =
      ValueNotifier<bool>(false);
  static final ValueNotifier<bool> privacyOptionsRequiredNotifier =
      ValueNotifier<bool>(false);

  static const String _prodInterstitialAdUnitId =
      String.fromEnvironment('ADMOB_INTERSTITIAL_ID');
  static const String _prodRewardedAdUnitId =
      String.fromEnvironment('ADMOB_REWARDED_ID');

  static String get interstitialAdUnitId => _prodInterstitialAdUnitId;
  static String get rewardedAdUnitId => _prodRewardedAdUnitId;
  static bool get isRewardedReady => rewardedReadyNotifier.value;

  static bool isValidAdUnitId(String id) {
    final trimmed = id.trim();
    if (!RegExp(r'^ca-app-pub-\d+/\d+$').hasMatch(trimmed)) return false;
    if (kReleaseMode && trimmed.contains('3940256099942544')) return false;
    return true;
  }

  static String _dateKey(DateTime dt) {
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '${dt.year}-$m-$d';
  }

  static String _todayKey() => _dateKey(DateTime.now());

  static int _nowUnix() => DateTime.now().millisecondsSinceEpoch ~/ 1000;

  static bool get isAdsRemoved => _adsRemoved;

  static bool get isStreakAdFreeActive => _adFreeUntilUnix > _nowUnix();

  static bool get isAdFreeToday =>
      _adsRemoved || adsPausedForSuspension || isStreakAdFreeActive;

  static int get streakDays => _streakDays;

  static Future<void> setAdsRemoved(bool value) async {
    _adsRemoved = value;
    adFreeTodayNotifier.value = isAdFreeToday;
    if (value) {
      _interstitialAd?.dispose();
      _interstitialAd = null;
      _interstitialRetryTimer?.cancel();
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefAdsRemoved, value);
  }

  static Future<void> initDailyState() async {
    final prefs = await SharedPreferences.getInstance();
    _lastOpenDate = prefs.getString(_prefLastOpenDate) ?? '';
    _adsRemoved = prefs.getBool(_prefAdsRemoved) ?? false;
    _streakDays = prefs.getInt(_prefStreakDays) ?? 0;
    _adFreeUntilUnix = prefs.getInt(_prefAdFreeUntilUnix) ?? 0;
    _pendingStreakNotice = prefs.getBool(_prefPendingStreakNotice) ?? false;
    _lastInterstitialUnix = prefs.getInt(_prefLastInterstitialUnix) ?? 0;
    _lastRewardedUnix = prefs.getInt(_prefLastRewardedUnix) ?? 0;

    final rawTimestamps = prefs.getStringList(_prefHourlyTimestamps) ?? const [];
    final cutoff = _nowUnix() - 3600;
    _hourlyInterstitialTimestamps = rawTimestamps
        .map((e) => int.tryParse(e) ?? 0)
        .where((ts) => ts >= cutoff)
        .toList();

    await recordAppOpenStreak();
    adFreeTodayNotifier.value = isAdFreeToday;
  }

  /// Tracks 4 consecutive calendar days of opening the app -> 24h No-Ads reward.
  static Future<bool> recordAppOpenStreak() async {
    final prefs = await SharedPreferences.getInstance();
    final today = _todayKey();
    if (_lastOpenDate == today) {
      adFreeTodayNotifier.value = isAdFreeToday;
      return false;
    }

    final yesterday = _dateKey(DateTime.now().subtract(const Duration(days: 1)));
    _streakDays = (_lastOpenDate == yesterday) ? _streakDays + 1 : 1;
    _lastOpenDate = today;

    if (_streakDays >= streakRewardDays) {
      final now = _nowUnix();
      _adFreeUntilUnix = max(_adFreeUntilUnix, now) + 86400;
      _streakDays = 0;
      _pendingStreakNotice = true;
      await prefs.setInt(_prefAdFreeUntilUnix, _adFreeUntilUnix);
      await prefs.setBool(_prefPendingStreakNotice, true);
    }

    await prefs.setString(_prefLastOpenDate, _lastOpenDate);
    await prefs.setInt(_prefStreakDays, _streakDays);
    adFreeTodayNotifier.value = isAdFreeToday;
    return true;
  }

  static Future<bool> consumeStreakAdFreeNotice() async {
    if (!_pendingStreakNotice) return false;
    _pendingStreakNotice = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefPendingStreakNotice, false);
    return true;
  }

  static void refreshAdFreeState() {
    adFreeTodayNotifier.value = isAdFreeToday;
  }

  /// Non-blocking UMP consent + MobileAds initialization (run after first frame).
  static Future<void> initializeAds() async {
    if (kIsWeb || _initialized) return;
    _initialized = true;

    final params = ConsentRequestParameters();
    ConsentInformation.instance.requestConsentInfoUpdate(
      params,
      () async {
        await _syncPrivacyOptionsStatus();
        ConsentForm.loadAndShowConsentFormIfRequired((formError) async {
          await _syncPrivacyOptionsStatus();
          if (await ConsentInformation.instance.canRequestAds()) {
            await _startMobileAds();
          }
        });
      },
      (error) async {
        debugPrint('UMP consent update error: ${error.message}');
        await _syncPrivacyOptionsStatus();
        if (await ConsentInformation.instance.canRequestAds()) {
          await _startMobileAds();
        }
      },
    );
  }

  static Future<void> _syncPrivacyOptionsStatus() async {
    try {
      final status =
          await ConsentInformation.instance.getPrivacyOptionsRequirementStatus();
      privacyOptionsRequiredNotifier.value =
          status == PrivacyOptionsRequirementStatus.required;
    } catch (_) {
      privacyOptionsRequiredNotifier.value = false;
    }
  }

  static void showPrivacyOptionsForm() {
    if (kIsWeb) return;
    ConsentForm.showPrivacyOptionsForm((formError) {
      if (formError != null) {
        debugPrint('Privacy options form error: ${formError.message}');
      }
      _syncPrivacyOptionsStatus();
    });
  }

  static Future<void> _startMobileAds() async {
    await MobileAds.instance.initialize();
    if (!isAdFreeToday) {
      loadInterstitialAd();
    }
    loadRewardedAd();
  }

  static void _scheduleRewardedRetry() {
    if (_rewardedBackoffAttempts >= _maxBackoffAttempts) return;
    _rewardedBackoffAttempts++;
    final exp = min(_rewardedBackoffAttempts - 1, 5);
    final delaySec = min(64, 1 << (exp + 1));
    _rewardedRetryTimer?.cancel();
    _rewardedRetryTimer = Timer(Duration(seconds: delaySec), () {
      loadRewardedAd();
    });
  }

  static void loadRewardedAd() {
    if (kIsWeb || _isRewardedLoading || _rewardedAd != null) return;
    if (!isValidAdUnitId(rewardedAdUnitId)) return;
    _isRewardedLoading = true;

    RewardedAd.load(
      adUnitId: rewardedAdUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _rewardedAd = ad;
          _isRewardedLoading = false;
          _rewardedBackoffAttempts = 0;
          rewardedReadyNotifier.value = true;
        },
        onAdFailedToLoad: (error) {
          _isRewardedLoading = false;
          _rewardedAd = null;
          rewardedReadyNotifier.value = false;
          debugPrint(
            'Failed to load RewardedAd: ${error.message} (code: ${error.code})',
          );
          _scheduleRewardedRetry();
        },
      ),
    );
  }

  static Future<void> grant24HoursAdFree() async {
    final now = _nowUnix();
    _adFreeUntilUnix = max(_adFreeUntilUnix, now) + 86400;
    _lastRewardedUnix = now;
    _interstitialAd?.dispose();
    _interstitialAd = null;
    adFreeTodayNotifier.value = isAdFreeToday;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefAdFreeUntilUnix, _adFreeUntilUnix);
    await prefs.setInt(_prefLastRewardedUnix, _lastRewardedUnix);
  }

  static Future<void> showRewardedAdFor24hAdFree(BuildContext context) async {
    if (kIsWeb || _rewardedAd == null) {
      loadRewardedAd();
      return;
    }
    final ad = _rewardedAd!;
    _rewardedAd = null;
    rewardedReadyNotifier.value = false;
    final messenger = ScaffoldMessenger.maybeOf(context);

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        loadRewardedAd();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        _scheduleRewardedRetry();
      },
    );

    await ad.show(
      onUserEarnedReward: (_, _) async {
        await grant24HoursAdFree();
        messenger?.showSnackBar(
          const SnackBar(
            content: Text('24 hours of ad-free reading unlocked!'),
          ),
        );
      },
    );
  }

  static String streakNotificationSuffix() {
    if (_adsRemoved) return '';
    if (isStreakAdFreeActive) {
      return ' 4-Day Streak complete! Enjoy 24 hours Ad-Free!';
    }
    if (_streakDays == 1) {
      return ' Open today (Day 2/4) toward a Free Ad-Free Day!';
    }
    if (_streakDays == 2) {
      return ' Open today (Day 3/4) toward a Free Ad-Free Day!';
    }
    if (_streakDays == 3) {
      return ' 1 more day (Day 4/4) to unlock 24 hours Ad-Free!';
    }
    return '';
  }

  static Future<void> markNoFillTodayAndNotify(String adUnitId) async {
    if (!isValidAdUnitId(adUnitId)) return;
    _noFillThisLaunch = true;
  }

  static Future<void> showNoAdsPopupIfNeeded(BuildContext context) async {
    if (_dialogCurrentlyVisible) return;
    if (ModalRoute.of(context)?.isCurrent != true) return;

    if (await consumeStreakAdFreeNotice()) {
      if (!context.mounted) return;
      _dialogCurrentlyVisible = true;
      await showDialog<void>(
        context: context,
        barrierDismissible: true,
        builder: (_) => NoAdsPopup(
          step: 1,
          isStreakReward: true,
          streakDays: _streakDays,
          isAdFreePurchased: _adsRemoved,
          isNoFill: false,
        ),
      );
      _dialogCurrentlyVisible = false;
      return;
    }

    if (_popupShownThisLaunch) return;

    final availableSteps = <int>[
      if (!SupportService.isAppRated) 0,
      if (!SupportService.isCoffeePurchased) 2,
    ];
    if (availableSteps.isEmpty) return;

    final selectedStep = availableSteps[Random().nextInt(availableSteps.length)];
    _popupShownThisLaunch = true;

    if (!context.mounted) return;
    _dialogCurrentlyVisible = true;
    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) => NoAdsPopup(
        step: selectedStep,
        isStreakReward: isStreakAdFreeActive && !_adsRemoved && !_noFillThisLaunch,
        streakDays: _streakDays,
        isAdFreePurchased: _adsRemoved,
        isNoFill: _noFillThisLaunch,
      ),
    );
    _dialogCurrentlyVisible = false;
  }

  static void _scheduleInterstitialRetry() {
    if (_interstitialBackoffAttempts >= _maxBackoffAttempts || isAdFreeToday) {
      return;
    }
    _interstitialBackoffAttempts++;
    final exp = min(_interstitialBackoffAttempts - 1, 5);
    final delaySec = min(64, 1 << (exp + 1));
    _interstitialRetryTimer?.cancel();
    _interstitialRetryTimer = Timer(Duration(seconds: delaySec), () {
      loadInterstitialAd();
    });
  }

  static void loadInterstitialAd() {
    if (kIsWeb || isAdFreeToday) return;
    if (_isAdLoading || _interstitialAd != null) return;
    if (!isValidAdUnitId(interstitialAdUnitId)) return;
    _isAdLoading = true;

    InterstitialAd.load(
      adUnitId: interstitialAdUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _interstitialAd = ad;
          _isAdLoading = false;
          _interstitialBackoffAttempts = 0;
          _noFillThisLaunch = false;
          debugPrint('InterstitialAd loaded successfully.');

          _interstitialAd!.fullScreenContentCallback =
              FullScreenContentCallback(
            onAdDismissedFullScreenContent: (ad) {
              ad.dispose();
              _interstitialAd = null;
              loadInterstitialAd();
            },
            onAdFailedToShowFullScreenContent: (ad, error) {
              debugPrint('InterstitialAd failed to show: ${error.message}');
              ad.dispose();
              _interstitialAd = null;
              _scheduleInterstitialRetry();
            },
          );
        },
        onAdFailedToLoad: (error) {
          _isAdLoading = false;
          _interstitialAd = null;
          debugPrint(
            'Failed to load InterstitialAd: ${error.message} (code: ${error.code})',
          );
          markNoFillTodayAndNotify(interstitialAdUnitId);
          _scheduleInterstitialRetry();
        },
      ),
    );
  }

  static Future<void> _savePacing() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefLastInterstitialUnix, _lastInterstitialUnix);
    await prefs.setStringList(
      _prefHourlyTimestamps,
      _hourlyInterstitialTimestamps.map((e) => e.toString()).toList(),
    );
  }

  /// Increments the navigation counter and enforces 3-step cadence + 120s cooldown + 10/hr cap + 60s warmup.
  static void incrementNavigation() {
    if (isAdFreeToday) return;
    _navigationCount++;
    if (_navigationCount % 3 == 0) {
      showInterstitialAd();
    }
  }

  static void showInterstitialAd() {
    if (isAdFreeToday) return;
    final now = _nowUnix();
    if (now - _sessionStartUnix < _sessionWarmupSec) return;
    if (_lastInterstitialUnix > 0 &&
        now - _lastInterstitialUnix < _minInterstitialCooldownSec) {
      return;
    }
    if (_lastRewardedUnix > 0 &&
        now - _lastRewardedUnix < _postRewardedCooldownSec) {
      return;
    }
    final cutoff = now - 3600;
    _hourlyInterstitialTimestamps =
        _hourlyInterstitialTimestamps.where((ts) => ts >= cutoff).toList();
    if (_hourlyInterstitialTimestamps.length >= _maxInterstitialsPerHour) {
      return;
    }

    if (_interstitialAd != null) {
      _lastInterstitialUnix = now;
      _hourlyInterstitialTimestamps.add(now);
      _savePacing();
      _interstitialAd!.show();
    } else {
      loadInterstitialAd();
    }
  }
}
