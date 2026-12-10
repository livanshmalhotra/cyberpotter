import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens the phone dialer or an official website, with a plain-language
/// fallback message if the device can't do it.
class Launcher {
  Launcher._();

  static Future<void> call(BuildContext context, String number) => _launch(
        context,
        Uri(scheme: 'tel', path: number),
        "Couldn't start the call. Dial $number from your phone app.",
      );

  static Future<void> open(BuildContext context, String url) => _launch(
        context,
        Uri.parse(url),
        "Couldn't open the website. Type ${url.replaceFirst(RegExp(r'^https?://'), '')} into your browser.",
        external: true,
      );

  static Future<void> _launch(BuildContext context, Uri uri, String failure, {bool external = false}) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      final ok = await launchUrl(
        uri,
        mode: external ? LaunchMode.externalApplication : LaunchMode.platformDefault,
      );
      if (!ok) messenger?.showSnackBar(SnackBar(content: Text(failure)));
    } catch (_) {
      messenger?.showSnackBar(SnackBar(content: Text(failure)));
    }
  }
}
