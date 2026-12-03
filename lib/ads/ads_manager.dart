import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Centralized AdMob configuration and Cinevo ad-frequency rules.
///
/// Rules:
/// - One interstitial after every 3 completed episodes (global across series).
/// - A rewarded-ad milestone becomes eligible after 4 distinct catalogue titles
///   (series or movies) have been opened. The app should offer it at a natural
///   completion point and only show it after the viewer opts in.
/// - The actual reward must be defined by the product before showing rewarded
///   ads. Call [completeRewardedContentMilestone] only after a reward is granted.
class AdsManager {
  AdsManager._();

  static const int episodesPerInterstitial = 3;
  static const int titlesPerRewardedOffer = 4;

  static const String _episodeCountKey = 'cinevo_ads_completed_episodes_v1';
  static const String _openedTitlesKey = 'cinevo_ads_opened_titles_v1';
  static const String _rewardedMilestonePendingKey =
      'cinevo_ads_rewarded_milestone_pending_v1';

  static InterstitialAd? _interstitialAd;
  static RewardedAd? _rewardedAd;
  static BannerAd? _bannerAd;
  static bool _interstitialLoading = false;
  static bool _rewardedLoading = false;
  static bool _bannerLoading = false;
  static bool _initialized = false;
  static bool _initializationFailed = false;

  /// True when a rewarded ad is ready to present immediately.
  static bool get isRewardedReady => _rewardedAd != null;

  // Test ad unit IDs (Google's official test IDs)
  static const String _testAppIdAndroid =
      'ca-app-pub-3940256099942544~3347511713';
  static const String _testInterstitialAdUnitAndroid =
      'ca-app-pub-3940256099942544/1033173712';
  static const String _testRewardedAdUnitAndroid =
      'ca-app-pub-3940256099942544/5224354917';
  static const String _testBannerAdUnitAndroid =
      'ca-app-pub-3940256099942544/6300978111';

  // Production ad unit IDs
  static const String _prodAppIdAndroid =
      'ca-app-pub-5650916439063125~8501918537';
  static const String _prodInterstitialAdUnitAndroid =
      'ca-app-pub-5650916439063125/2614184493';
  static const String _prodRewardedAdUnitAndroid =
      'ca-app-pub-5650916439063125/2554474744';
  static const String _prodBannerAdUnitAndroid =
      'ca-app-pub-5650916439063125/1880669865';

  /// Whether we're in debug/test mode (use test ad IDs)
  static bool get _isTestMode {
    // Use test IDs in debug mode, or when explicitly enabled
    return kDebugMode;
  }

  /// App ID used for iOS programmatic initialization (Android reads from manifest).
  /// In debug mode, uses Google's test App ID.
  static String get _appId {
    if (Platform.isAndroid) {
      return _isTestMode ? _testAppIdAndroid : _prodAppIdAndroid;
    }
    if (Platform.isIOS) return '';
    throw UnsupportedError('Unsupported platform');
  }

  static String? get _bannerAdUnit {
    if (Platform.isAndroid) {
      return _isTestMode ? _testBannerAdUnitAndroid : _prodBannerAdUnitAndroid;
    }
    if (Platform.isIOS) return '';
    return null;
  }

  static String? get _interstitialAdUnit {
    if (Platform.isAndroid) {
      return _isTestMode
          ? _testInterstitialAdUnitAndroid
          : _prodInterstitialAdUnitAndroid;
    }
    if (Platform.isIOS) return '';
    return null;
  }

  static String? get _rewardedAdUnit {
    if (Platform.isAndroid) {
      return _isTestMode
          ? _testRewardedAdUnitAndroid
          : _prodRewardedAdUnitAndroid;
    }
    if (Platform.isIOS) return '';
    return null;
  }

  /// Get a banner ad widget for placement in UI (e.g., home screen)
  static BannerAd? createBannerAd() {
    final adUnitId = _bannerAdUnit;
    if (adUnitId == null || adUnitId.isEmpty || !_initialized) {
      _log('Cannot create banner: unit ID empty or SDK not initialized');
      return null;
    }

    final banner = BannerAd(
      adUnitId: adUnitId,
      request: const AdRequest(),
      size: AdSize.banner,
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          _log('Banner ad loaded');
          _bannerAd = ad as BannerAd;
          _bannerLoading = false;
        },
        onAdFailedToLoad: (ad, error) {
          _log(
            'Banner ad failed to load: ${error.message} (code: ${error.code})',
          );
          ad.dispose();
          _bannerLoading = false;
          Future.delayed(const Duration(seconds: 60), () {
            unawaited(_tryLoadBanner());
          });
        },
        onAdOpened: (ad) => _log('Banner ad opened'),
        onAdClosed: (ad) => _log('Banner ad closed'),
      ),
    );

    _bannerLoading = true;
    banner.load();
    return banner;
  }

  static Future<void> _tryLoadBanner() async {
    if (!_bannerLoading && _bannerAd == null) {
      createBannerAd();
    }
  }

  static Future<void> initialize() async {
    if (_initialized) {
      _log('Already initialized, skipping');
      return;
    }
    if (_initializationFailed) {
      _log('Initialization previously failed, retrying');
    }

    try {
      _log(
        'Initializing MobileAds SDK (testMode: $_isTestMode, appId: $_appId)',
      );
      final initFuture = MobileAds.instance.initialize();

      // Set up a timeout for initialization
      await initFuture.timeout(
        const Duration(seconds: 10),
        onTimeout: () {
          _log('MobileAds initialization timed out');
          throw TimeoutException('MobileAds initialization timed out');
        },
      );

      _initialized = true;
      _initializationFailed = false;
      _log('MobileAds SDK initialized successfully');

      // Preload ads after successful initialization
      unawaited(_preloadAds());
    } catch (error) {
      _initializationFailed = true;
      _log('MobileAds initialization failed: $error');
      rethrow;
    }
  }

  static Future<void> _preloadAds() async {
    await Future.wait([loadInterstitialAd(), loadRewardedAd()]);
  }

  static Future<void> loadInterstitialAd() async {
    final adUnitId = _interstitialAdUnit;
    if (adUnitId == null || adUnitId.isEmpty) {
      _log('No interstitial ad unit ID configured');
      return;
    }
    if (_interstitialLoading || _interstitialAd != null) {
      _log('Interstitial already loaded or loading, skipping');
      return;
    }

    if (!_initialized) {
      _log('SDK not initialized, cannot load interstitial');
      return;
    }

    _interstitialLoading = true;
    _log('Loading interstitial ad...');

    try {
      await InterstitialAd.load(
        adUnitId: adUnitId,
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (ad) {
            _interstitialAd = ad;
            _interstitialLoading = false;
            _log('Interstitial ad loaded successfully');

            ad.fullScreenContentCallback = FullScreenContentCallback(
              onAdDismissedFullScreenContent: (shownAd) {
                _log('Interstitial dismissed');
                shownAd.dispose();
                _interstitialAd = null;
                // Preload next interstitial
                unawaited(loadInterstitialAd());
              },
              onAdFailedToShowFullScreenContent: (failedAd, error) {
                _log(
                  'Interstitial failed to show: ${error.message} (code: ${error.code})',
                );
                failedAd.dispose();
                _interstitialAd = null;
                // Retry loading after a short delay
                Future.delayed(const Duration(seconds: 30), () {
                  unawaited(loadInterstitialAd());
                });
              },
              onAdImpression: (ad) {
                _log('Interstitial impression recorded');
              },
              onAdClicked: (ad) {
                _log('Interstitial clicked');
              },
            );
          },
          onAdFailedToLoad: (error) {
            _interstitialAd = null;
            _interstitialLoading = false;
            _log(
              'Interstitial failed to load: ${error.message} (code: ${error.code})',
            );
            // Retry after delay
            Future.delayed(const Duration(seconds: 60), () {
              unawaited(loadInterstitialAd());
            });
          },
        ),
      );
    } catch (error) {
      _interstitialLoading = false;
      _log('Exception loading interstitial: $error');
      Future.delayed(const Duration(seconds: 60), () {
        unawaited(loadInterstitialAd());
      });
    }
  }

  /// Returns true if an ad was shown. If no ad is ready, playback can continue.
  static Future<bool> showInterstitialAd() async {
    if (!_initialized) {
      _log('SDK not initialized, cannot show interstitial');
      return false;
    }

    final ad = _interstitialAd;
    if (ad == null) {
      _log('Interstitial not ready; continuing playback');
      await loadInterstitialAd();
      return false;
    }

    _interstitialAd = null;
    _log('Showing interstitial ad...');

    final completer = Completer<bool>();

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (shownAd) {
        _log('Interstitial dismissed by user');
        shownAd.dispose();
        // Preload next interstitial
        unawaited(loadInterstitialAd());
        if (!completer.isCompleted) completer.complete(true);
      },
      onAdFailedToShowFullScreenContent: (failedAd, error) {
        _log(
          'Interstitial failed to show: ${error.message} (code: ${error.code})',
        );
        failedAd.dispose();
        unawaited(loadInterstitialAd());
        if (!completer.isCompleted) completer.complete(false);
      },
      onAdImpression: (ad) {
        _log('Interstitial impression recorded');
      },
      onAdClicked: (ad) {
        _log('Interstitial clicked');
      },
    );

    try {
      await ad.show();
      _log('Interstitial show() completed');
    } catch (error) {
      _log('Exception during interstitial show: $error');
      ad.dispose();
      unawaited(loadInterstitialAd());
      if (!completer.isCompleted) completer.complete(false);
    }

    return completer.future;
  }

  static Future<void> loadRewardedAd() async {
    final adUnitId = _rewardedAdUnit;
    if (adUnitId == null || adUnitId.isEmpty) {
      _log('No rewarded ad unit ID configured');
      return;
    }
    if (_rewardedLoading || _rewardedAd != null) {
      _log('Rewarded ad already loaded or loading, skipping');
      return;
    }

    if (!_initialized) {
      _log('SDK not initialized, cannot load rewarded ad');
      return;
    }

    _rewardedLoading = true;
    _log('Loading rewarded ad...');

    try {
      await RewardedAd.load(
        adUnitId: adUnitId,
        request: const AdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (ad) {
            _rewardedAd = ad;
            _rewardedLoading = false;
            _log('Rewarded ad loaded successfully');

            ad.fullScreenContentCallback = FullScreenContentCallback(
              onAdDismissedFullScreenContent: (closedAd) {
                _log('Rewarded ad dismissed');
                closedAd.dispose();
                _rewardedAd = null;
                unawaited(loadRewardedAd());
              },
              onAdFailedToShowFullScreenContent: (failedAd, error) {
                _log(
                  'Rewarded ad failed to show: ${error.message} (code: ${error.code})',
                );
                failedAd.dispose();
                _rewardedAd = null;
                Future.delayed(const Duration(seconds: 30), () {
                  unawaited(loadRewardedAd());
                });
              },
              onAdImpression: (ad) {
                _log('Rewarded ad impression recorded');
              },
              onAdClicked: (ad) {
                _log('Rewarded ad clicked');
              },
            );
          },
          onAdFailedToLoad: (error) {
            _rewardedAd = null;
            _rewardedLoading = false;
            _log(
              'Rewarded ad failed to load: ${error.message} (code: ${error.code})',
            );
            Future.delayed(const Duration(seconds: 60), () {
              unawaited(loadRewardedAd());
            });
          },
        ),
      );
    } catch (error) {
      _rewardedLoading = false;
      _log('Exception loading rewarded ad: $error');
      Future.delayed(const Duration(seconds: 60), () {
        unawaited(loadRewardedAd());
      });
    }
  }

  /// Shows a rewarded ad only after an explicit user action.
  /// [onRewarded] must grant the reward promised in the opt-in UI.
  static Future<bool> showRewardedAd({
    required VoidCallback onRewarded,
    VoidCallback? onFailed,
  }) async {
    if (!_initialized) {
      _log('SDK not initialized, cannot show rewarded ad');
      onFailed?.call();
      return false;
    }

    final ad = _rewardedAd;
    if (ad == null) {
      _log('Rewarded ad not ready');
      await loadRewardedAd();
      onFailed?.call();
      return false;
    }

    _rewardedAd = null;
    _log('Showing rewarded ad...');

    var earnedReward = false;
    final completer = Completer<bool>();

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (closedAd) {
        _log('Rewarded ad dismissed (earned: $earnedReward)');
        closedAd.dispose();
        unawaited(loadRewardedAd());
        if (!completer.isCompleted) completer.complete(earnedReward);
      },
      onAdFailedToShowFullScreenContent: (failedAd, error) {
        _log(
          'Rewarded ad failed to show: ${error.message} (code: ${error.code})',
        );
        failedAd.dispose();
        unawaited(loadRewardedAd());
        onFailed?.call();
        if (!completer.isCompleted) completer.complete(false);
      },
      onAdImpression: (ad) {
        _log('Rewarded ad impression recorded');
      },
      onAdClicked: (ad) {
        _log('Rewarded ad clicked');
      },
    );

    try {
      await ad.show(
        onUserEarnedReward: (_, reward) {
          earnedReward = true;
          _log('Reward earned: ${reward.amount} ${reward.type}');
          onRewarded();
        },
      );
      _log('Rewarded show() completed');
    } catch (error) {
      _log('Exception during rewarded show: $error');
      ad.dispose();
      unawaited(loadRewardedAd());
      onFailed?.call();
      if (!completer.isCompleted) completer.complete(false);
    }

    return completer.future;
  }

  /// Incremented only when an episode actually reaches its end.
  /// Returns true every third completion and resets the cycle to zero.
  static Future<bool> recordCompletedEpisode() async {
    final prefs = await SharedPreferences.getInstance();
    var count = prefs.getInt(_episodeCountKey) ?? 0;
    count++;
    _log('Episode completed, count now: $count');

    if (count >= episodesPerInterstitial) {
      await prefs.setInt(_episodeCountKey, 0);
      _log('Interstitial eligible (every 3 episodes)');
      return true;
    }
    await prefs.setInt(_episodeCountKey, count);
    return false;
  }

  static Future<int> completedEpisodesInCurrentCycle() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_episodeCountKey) ?? 0;
  }

  /// Tracks distinct series/movie IDs, not repeat taps on the same title.
  /// Returns true once four distinct titles have been opened in the current
  /// milestone cycle. The set remains pending until the reward is granted.
  static Future<bool> recordContentOpened(String contentId) async {
    final id = contentId.trim();
    if (id.isEmpty) {
      _log('recordContentOpened called with empty ID');
      return false;
    }

    final prefs = await SharedPreferences.getInstance();
    final opened = (prefs.getStringList(_openedTitlesKey) ?? <String>[])
        .toSet();

    if (opened.contains(id)) {
      _log(
        'Content already opened in this cycle: $id (unique count: ${opened.length})',
      );
      return false;
    }

    opened.add(id);
    await prefs.setStringList(_openedTitlesKey, opened.toList());
    _log('New content opened: $id (unique count: ${opened.length})');

    if (opened.length >= titlesPerRewardedOffer) {
      // Mark milestone as pending for the next natural completion point
      await prefs.setBool(_rewardedMilestonePendingKey, true);
      _log('Rewarded milestone PENDING (4 unique titles opened)');
      return true;
    }
    return false;
  }

  static Future<bool> isRewardedContentMilestoneReady() async {
    final prefs = await SharedPreferences.getInstance();
    final pending = prefs.getBool(_rewardedMilestonePendingKey) ?? false;
    if (pending) {
      _log('Rewarded milestone is READY to offer');
    }
    return pending;
  }

  /// Call only after the user has earned and received the promised reward.
  static Future<void> completeRewardedContentMilestone() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_openedTitlesKey);
    await prefs.setBool(_rewardedMilestonePendingKey, false);
    _log('Rewarded milestone COMPLETED, counter reset');
  }

  /// Check if a rewarded milestone is pending (for UI to offer it)
  static Future<bool> hasPendingRewardedMilestone() async {
    return isRewardedContentMilestoneReady();
  }

  static void dispose() {
    _log('Disposing ads');
    _interstitialAd?.dispose();
    _rewardedAd?.dispose();
    _bannerAd?.dispose();
    _interstitialAd = null;
    _rewardedAd = null;
    _bannerAd = null;
    _interstitialLoading = false;
    _rewardedLoading = false;
    _bannerLoading = false;
  }

  static void _log(String message) {
    debugPrint('[CINEVO_ADS] $message');
  }
}

/// Helper to run async functions without awaiting
void unawaited(Future<void> future) {
  future.then(
    (_) {},
    onError: (error) {
      debugPrint('[CINEVO_ADS] Unawaited future error: $error');
    },
  );
}
