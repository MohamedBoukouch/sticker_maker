import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../ads/ads_manager.dart';

/// Shared rewarded-ad gate and progress UI for every WhatsApp export entry point.
/// The supplied registration callback is never invoked unless the reward callback fires.
class WhatsAppExportService {
  WhatsAppExportService._();
  static bool _busy = false;
  static bool get isBusy => _busy;

  static Future<String> export({
    required Future<String> Function() registerSticker,
    String loadingTitle = 'Preparing your WhatsApp sticker...',
    String loadingMessage = 'Your sticker is being optimized and prepared. Please wait a moment.',
  }) async {
    if (_busy) return 'busy';
    _busy = true;
    var loadingVisible = false;
    try {
      final adWasReady = AdsManager.isRewardedReady;
      final earned = await AdsManager.showRewardedAd(onRewarded: () {});
      if (!earned) {
        return adWasReady ? 'not_rewarded' : 'ad_unavailable';
      }

      // Show progress as soon as the rewarded ad returns to the app.
      Get.dialog<void>(
        PopScope(
          canPop: false,
          child: Dialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 26),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: 66,
                  height: 66,
                  decoration: const BoxDecoration(color: Color(0xFFEDE9FF), shape: BoxShape.circle),
                  child: const Padding(
                    padding: EdgeInsets.all(18),
                    child: CircularProgressIndicator(strokeWidth: 3, color: Color(0xFF7357F5)),
                  ),
                ),
                const SizedBox(height: 18),
                Text(loadingTitle, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Color(0xFF262433))),
                const SizedBox(height: 8),
                Text(loadingMessage, textAlign: TextAlign.center, style: const TextStyle(height: 1.4, fontSize: 13, color: Color(0xFF777586))),
              ]),
            ),
          ),
        ),
        barrierDismissible: false,
      );
      loadingVisible = true;

      final status = await registerSticker();
      return status;
    } catch (error) {
      debugPrint('[WHATSAPP_EXPORT] $error');
      return 'error';
    } finally {
      if (loadingVisible && (Get.isDialogOpen ?? false)) Get.back<void>();
      _busy = false;
    }
  }

  static void showResultMessage(String status) {
    final message = switch (status) {
      'not_rewarded' => 'The reward was not completed. Watch the full ad to unlock WhatsApp export.',
      'ad_unavailable' => 'A video ad is not available right now. Please try again in a moment.',
      'ok' => 'WhatsApp opened. Confirm adding the sticker pack in WhatsApp.',
      'no_whatsapp' => 'WhatsApp is not installed on this device.',
      'not_installed' => 'The native WhatsApp sticker integration is unavailable. Rebuild the Android app with its native sticker module.',
      'error:unconfirmed' => 'WhatsApp did not confirm the import. Check WhatsApp before trying again.',
      'ios' => 'WhatsApp sticker-pack export is currently supported on Android only.',
      'cancelled' => 'Sticker-pack import was cancelled.',
      'busy' => 'An export is already in progress. Please wait.',
      'error:download' => 'Could not download the sticker. Check your connection and try again.',
      'unsupported_format' => 'This sticker does not have a supported WhatsApp format.',
      _ when status.startsWith('need_more_stickers:') => 'Sticker saved to your pack. Add more stickers to meet WhatsApp pack requirements.',
      _ => 'Could not prepare the WhatsApp sticker. Please try again.',
    };
    Get.snackbar('Sticker', message, snackPosition: SnackPosition.BOTTOM, margin: const EdgeInsets.all(14), duration: const Duration(seconds: 4));
  }
}
