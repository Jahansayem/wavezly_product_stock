import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/my_app.dart';
import 'package:wavezly/screens/app_training_screen.dart';
import 'package:wavezly/screens/bakirkhata.dart';
import 'package:wavezly/screens/product_list_screen.dart';
import 'package:wavezly/screens/settings_page.dart';
import 'package:wavezly/screens/subscription_screen.dart';
import 'package:wavezly/services/promo_service.dart';
import 'package:wavezly/utils/color_palette.dart';

/// In-app targets for a promo CTA written as `halkhata://<route>`.
final Map<String, WidgetBuilder> promoRoutes = {
  'products': (_) => const ProductListScreen(),
  'due': (_) => const CustomersPage(),
  'subscription': (_) => const SubscriptionScreen(),
  'training': (_) => const AppTrainingScreen(),
  'settings': (_) => const SettingsPage(),
};

/// Launch promo from the `app_promos` table: image, title, body and one CTA.
/// Closes on back, on a tap outside, or on the × in the corner.
class PromoDialog extends StatelessWidget {
  const PromoDialog({super.key, required this.promo});

  final AppPromo promo;

  static Future<void> show(BuildContext context, AppPromo promo) {
    return showDialog<void>(
      context: context,
      builder: (_) => PromoDialog(promo: promo),
    );
  }

  /// Opens [url]: `halkhata://<route>` in the app, anything else externally.
  static Future<void> openCta(String url) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null) return;
    if (uri.scheme == 'halkhata') {
      final route = uri.host.isNotEmpty
          ? uri.host
          : uri.pathSegments.isNotEmpty
              ? uri.pathSegments.first
              : '';
      final builder = promoRoutes[route];
      final nav = MyApp.navigatorKey.currentState;
      if (builder != null && nav != null) {
        nav.push(MaterialPageRoute(builder: builder));
      }
      return;
    }
    if (uri.scheme == 'http' || uri.scheme == 'https') {
      try {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (e) {
        debugPrint('PromoDialog: could not open $url: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.maybeOf(context);
    final image = promo.imageUrl;
    final ctaLabel = promo.ctaLabel;
    final ctaUrl = promo.ctaUrl;
    return Dialog(
      backgroundColor: ColorPalette.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Stack(
        children: [
          SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (image != null)
                  Image.network(
                    image,
                    fit: BoxFit.cover,
                    height: 180,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    image != null ? 20 : 44,
                    20,
                    ctaLabel != null ? 8 : 24,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        promo.title,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.notoSansBengali(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                          height: 1.3,
                        ),
                      ),
                      if (promo.body.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          promo.body,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.notoSansBengali(
                            fontSize: 16,
                            color: ColorPalette.gray600,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (ctaLabel != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    child: SizedBox(
                      height: HkSize.button,
                      child: TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: ColorPalette.primary,
                          textStyle: HkText.button.copyWith(fontSize: 16),
                        ),
                        onPressed: () {
                          Navigator.of(context).pop();
                          if (ctaUrl != null) openCta(ctaUrl);
                        },
                        child: Text(ctaLabel),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Positioned(
            top: 4,
            right: 4,
            child: IconButton(
              tooltip: s.popupClose,
              onPressed: () => Navigator.of(context).pop(),
              style: IconButton.styleFrom(
                backgroundColor: image != null
                    ? Colors.black.withValues(alpha: 0.35)
                    : Colors.transparent,
                foregroundColor:
                    image != null ? Colors.white : ColorPalette.gray600,
              ),
              icon: const Icon(Icons.close, size: 20),
            ),
          ),
        ],
      ),
    );
  }
}
