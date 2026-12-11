import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/services/subscription_purchase_service.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/widgets/hk/hk.dart';

/// Opens [start]'s EPS page in the browser, then waits: checks the payment
/// each time the app comes back to the front, or on "পেমেন্ট যাচাই করুন".
/// Pops with the final status ('approved' / 'rejected'), or null when
/// closed while still pending.
class EpsCheckoutSheet extends StatefulWidget {
  const EpsCheckoutSheet({
    super.key,
    required this.gateway,
    required this.start,
    this.openUrl = _openExternal,
  });

  final EpsCheckoutGateway gateway;
  final EpsCheckoutStart start;

  /// Opens the payment page (replaced in tests).
  final Future<bool> Function(Uri url) openUrl;

  static Future<bool> _openExternal(Uri url) =>
      launchUrl(url, mode: LaunchMode.externalApplication);

  static Future<String?> show(
    BuildContext context, {
    required EpsCheckoutGateway gateway,
    required EpsCheckoutStart start,
    Future<bool> Function(Uri url)? openUrl,
  }) {
    return showModalBottomSheet<String>(
      context: context,
      isDismissible: false,
      backgroundColor: ColorPalette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => EpsCheckoutSheet(
        gateway: gateway,
        start: start,
        openUrl: openUrl ?? _openExternal,
      ),
    );
  }

  @override
  State<EpsCheckoutSheet> createState() => _EpsCheckoutSheetState();
}

class _EpsCheckoutSheetState extends State<EpsCheckoutSheet>
    with WidgetsBindingObserver {
  bool _checking = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _open());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  Future<void> _open() async {
    await widget.openUrl(widget.start.redirectUrl);
  }

  Future<void> _check() async {
    if (_checking || !mounted) return;
    final s = AppStrings.maybeOf(context);
    setState(() {
      _checking = true;
      _message = null;
    });
    try {
      final status = await widget.gateway
          .epsCheckoutStatus(widget.start.merchantTransactionId);
      if (!mounted) return;
      if (status == 'approved' || status == 'rejected') {
        Navigator.pop(context, status);
        return;
      }
      setState(() => _message = s.subEpsStillPending);
    } catch (_) {
      if (mounted) setState(() => _message = s.subEpsStillPending);
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.maybeOf(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    s.subEpsWaitTitle,
                    style: GoogleFonts.notoSansBengali(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: ColorPalette.gray800,
                    ),
                  ),
                ),
                HkIconButton(
                  icon: Icons.close,
                  tooltip: MaterialLocalizations.of(context).closeButtonLabel,
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              s.subEpsWaitBody,
              style: GoogleFonts.notoSansBengali(
                fontSize: 14,
                color: ColorPalette.gray700,
              ),
            ),
            if (_message != null) ...[
              const SizedBox(height: 12),
              Text(
                _message!,
                style: GoogleFonts.notoSansBengali(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: ColorPalette.warningAmber,
                ),
              ),
            ],
            const SizedBox(height: 16),
            HkPrimaryButton(
              label: s.subEpsCheck,
              onPressed: _checking ? null : _check,
            ),
            const SizedBox(height: 8),
            HkOutlinedButton(
              label: s.subEpsReopen,
              onPressed: _open,
            ),
          ],
        ),
      ),
    );
  }
}
