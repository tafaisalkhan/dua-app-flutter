import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'ad_service.dart';

/// Handles Rate App, Share App, Remove Ads ($4.99), and Coffee ($1.99) IAP.
class SupportService {
  SupportService._();

  static const String coffeeProductId = 'cofee';
  static const String removeAdsProductId = 'remove_ads';
  static const String packageId = 'com.nextlevel.duaulanbiya';
  static const String playStoreUrl =
      'https://play.google.com/store/apps/details?id=$packageId';

  static const String _prefAppRated = 'support_app_rated';
  static const String _prefCoffeePurchased = 'support_coffee_purchased';

  static final ValueNotifier<bool> appRatedNotifier = ValueNotifier<bool>(false);
  static final ValueNotifier<bool> coffeePurchasedNotifier =
      ValueNotifier<bool>(false);

  static bool get isAppRated => appRatedNotifier.value;
  static bool get isCoffeePurchased => coffeePurchasedNotifier.value;

  static StreamSubscription<List<PurchaseDetails>>? _purchaseSub;
  static bool _initialized = false;
  static bool _updateCheckedThisLaunch = false;

  static Future<void> loadSupportState() async {
    final prefs = await SharedPreferences.getInstance();
    appRatedNotifier.value = prefs.getBool(_prefAppRated) ?? false;
    coffeePurchasedNotifier.value = prefs.getBool(_prefCoffeePurchased) ?? false;
  }

  static Future<void> markAppRated() async {
    if (appRatedNotifier.value) return;
    appRatedNotifier.value = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefAppRated, true);
  }

  static Future<void> markCoffeePurchased() async {
    if (coffeePurchasedNotifier.value) return;
    coffeePurchasedNotifier.value = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefCoffeePurchased, true);
  }

  static void init() {
    if (_initialized || kIsWeb) return;
    _initialized = true;
    _purchaseSub = InAppPurchase.instance.purchaseStream.listen(
      _onPurchaseUpdated,
      onError: (Object error) {
        debugPrint('Coffee IAP stream error: $error');
      },
    );
  }

  static void dispose() {
    _purchaseSub?.cancel();
    _purchaseSub = null;
    _initialized = false;
  }

  static Future<void> _onPurchaseUpdated(List<PurchaseDetails> purchases) async {
    for (final purchase in purchases) {
      if (purchase.status == PurchaseStatus.purchased ||
          purchase.status == PurchaseStatus.restored) {
        if (purchase.productID == removeAdsProductId) {
          await AdService.setAdsRemoved(true);
        } else if (purchase.productID == coffeeProductId) {
          await markCoffeePurchased();
        }
        debugPrint('Purchase completed: ${purchase.productID}');
      } else if (purchase.status == PurchaseStatus.error) {
        debugPrint('Purchase error: ${purchase.error?.message}');
      }
      if (purchase.pendingCompletePurchase) {
        await InAppPurchase.instance.completePurchase(purchase);
      }
    }
  }

  static Future<void> rateApp(BuildContext context) async {
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    int selectedStars = 5;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Rate Dua-ul-Anbiya',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Color(0xFF2C3E50),
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'How would you rate your experience?',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFF555555)),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (i) {
                  final star = i + 1;
                  return IconButton(
                    onPressed: () => setDialogState(() => selectedStars = star),
                    icon: Icon(
                      star <= selectedStars
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      color: const Color(0xFFC68B2C),
                      size: 34,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    constraints: const BoxConstraints(),
                  );
                }),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: const Text(
                'Later',
                style: TextStyle(color: Color(0xFF888888)),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.of(dialogCtx).pop();
                await markAppRated();
                messenger?.showSnackBar(
                  SnackBar(
                    content: Text(
                      'Thank you for rating us $selectedStars star${selectedStars == 1 ? '' : 's'}!',
                    ),
                  ),
                );
                if (!kIsWeb && selectedStars >= 4) {
                  try {
                    final inAppReview = InAppReview.instance;
                    if (await inAppReview.isAvailable()) {
                      await inAppReview.requestReview();
                    }
                  } catch (e) {
                    debugPrint('InAppReview error: $e');
                  }
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1F7A5A),
                foregroundColor: Colors.white,
              ),
              child: const Text('Submit'),
            ),
          ],
        ),
      ),
    );
  }

  static Future<void> shareApp() async {
    await Share.share(
      'Check out Dua ul Anbiya — daily prophetic Duas & reminders!\n$playStoreUrl',
    );
  }

  static Future<void> _purchaseProduct(
    BuildContext context, {
    required String productId,
    required bool consumable,
  }) async {
    if (kIsWeb) return;
    init();
    final available = await InAppPurchase.instance.isAvailable();
    if (!available) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Google Play Billing is unavailable on this device.'),
          ),
        );
      }
      return;
    }

    final response =
        await InAppPurchase.instance.queryProductDetails({productId});
    if (response.productDetails.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Product ($productId) is not configured in Play Console yet.',
            ),
          ),
        );
      }
      return;
    }

    final param = PurchaseParam(productDetails: response.productDetails.first);
    if (consumable) {
      await InAppPurchase.instance.buyConsumable(purchaseParam: param);
    } else {
      await InAppPurchase.instance.buyNonConsumable(purchaseParam: param);
    }
  }

  static Future<void> buyCoffee(BuildContext context) async {
    await _purchaseProduct(
      context,
      productId: coffeeProductId,
      consumable: true,
    );
  }

  static Future<void> buyRemoveAds(BuildContext context) async {
    await _purchaseProduct(
      context,
      productId: removeAdsProductId,
      consumable: false,
    );
  }

  static Future<void> restorePurchases(BuildContext context) async {
    if (kIsWeb) return;
    init();
    await InAppPurchase.instance.restorePurchases();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Checking previous purchases...')),
      );
    }
  }

  static Future<void> checkForAppUpdate(BuildContext context) async {
    if (kIsWeb || _updateCheckedThisLaunch) return;
    _updateCheckedThisLaunch = true;
    try {
      final info = await InAppUpdate.checkForUpdate();
      if (info.updateAvailability != UpdateAvailability.updateAvailable &&
          info.updateAvailability !=
              UpdateAvailability.developerTriggeredUpdateInProgress) {
        return;
      }
      if (!context.mounted) return;

      await showDialog<void>(
        context: context,
        builder: (dialogCtx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Update Available',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Color(0xFF2C3E50),
            ),
          ),
          content: const Text(
            'A newer version of Dua-ul-Anbiya is available on Google Play. Update now for the latest improvements!',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: const Text(
                'Later',
                style: TextStyle(color: Color(0xFF888888)),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.of(dialogCtx).pop();
                try {
                  if (info.immediateUpdateAllowed) {
                    await InAppUpdate.performImmediateUpdate();
                  } else if (info.flexibleUpdateAllowed) {
                    await InAppUpdate.startFlexibleUpdate();
                    await InAppUpdate.completeFlexibleUpdate();
                  } else {
                    await launchUrl(
                      Uri.parse(playStoreUrl),
                      mode: LaunchMode.externalApplication,
                    );
                  }
                } catch (e) {
                  debugPrint('In-app update failed: $e');
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1F7A5A),
                foregroundColor: Colors.white,
              ),
              child: const Text('Update Now'),
            ),
          ],
        ),
      );
    } catch (e) {
      debugPrint('Update check skipped: $e');
    }
  }
}
