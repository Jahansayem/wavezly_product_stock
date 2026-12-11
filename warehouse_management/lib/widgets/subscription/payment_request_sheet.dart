import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/models/subscription_purchase.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/number_formatter.dart';
import 'package:wavezly/widgets/hk/hk.dart';
import 'package:wavezly/widgets/subscription/payment_method_tile.dart';

/// Bottom sheet after tapping a mobile-banking tile: "X নম্বরে Send Money
/// করুন" with a copy button, the amount, a transaction id field and the
/// submit button. Pops with `true` once [onSubmit] succeeds.
class PaymentRequestSheet extends StatefulWidget {
  const PaymentRequestSheet({
    super.key,
    required this.channel,
    required this.amountBdt,
    required this.footnote,
    required this.onSubmit,
  });

  final SubscriptionPaymentChannel channel;
  final num amountBdt;
  final String footnote;
  final Future<void> Function(String transactionId) onSubmit;

  static Future<bool?> show(
    BuildContext context, {
    required SubscriptionPaymentChannel channel,
    required num amountBdt,
    required String footnote,
    required Future<void> Function(String transactionId) onSubmit,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: ColorPalette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => PaymentRequestSheet(
        channel: channel,
        amountBdt: amountBdt,
        footnote: footnote,
        onSubmit: onSubmit,
      ),
    );
  }

  @override
  State<PaymentRequestSheet> createState() => _PaymentRequestSheetState();
}

class _PaymentRequestSheetState extends State<PaymentRequestSheet> {
  final TextEditingController _trx = TextEditingController();
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _trx.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final s = AppStrings.maybeOf(context);
    final trxId = _trx.text.trim();
    if (trxId.isEmpty) {
      setState(() => _error = s.subPayNeedTrx);
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.onSubmit(trxId);
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = s.subPayFailed;
      });
    }
  }

  void _copy() {
    final s = AppStrings.maybeOf(context);
    Clipboard.setData(ClipboardData(text: widget.channel.accountNumber));
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text(s.subPayCopied, style: GoogleFonts.notoSansBengali()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.maybeOf(context);
    final channel = widget.channel;
    final instructions = channel.instructionsBn?.trim() ?? '';
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: ColorPalette.gray300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 28,
                    decoration: BoxDecoration(
                      color: PaymentMethodTile.colorFor(channel.method),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      channel.labelBn,
                      style: _style(18, FontWeight.w700),
                    ),
                  ),
                ],
              ),
              const Divider(height: 24, color: ColorPalette.gray200),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      s.subPaySendMoneyTo(channel.accountNumber),
                      style: _style(16, FontWeight.w600),
                    ),
                  ),
                  HkIconButton(
                    icon: Icons.copy_rounded,
                    tooltip: s.subPayCopy,
                    onPressed: _copy,
                  ),
                ],
              ),
              if (instructions.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(instructions,
                    style: _style(14, FontWeight.w400, ColorPalette.gray700)),
              ],
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: HkSpace.cardPadding, vertical: 10),
                decoration: BoxDecoration(
                  color: ColorPalette.yellow50,
                  borderRadius: BorderRadius.circular(HkRadius.card),
                ),
                child: Row(
                  children: [
                    Expanded(child: Text(s.subPayAmount, style: _style(14))),
                    Text(
                      formatTaka(widget.amountBdt),
                      style: _style(18, FontWeight.w700),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(s.subPayTrxId, style: _style(14, FontWeight.w600)),
              const SizedBox(height: 6),
              TextField(
                controller: _trx,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
                style: _style(16, FontWeight.w600),
                decoration: InputDecoration(
                  hintText: s.subPayTrxHint,
                  hintStyle: _style(14, FontWeight.w400, ColorPalette.gray400),
                  errorText: _error,
                  isDense: true,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(HkRadius.card),
                    borderSide: const BorderSide(color: ColorPalette.gray300),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(HkRadius.card),
                    borderSide: const BorderSide(color: ColorPalette.gray300),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(HkRadius.card),
                    borderSide: const BorderSide(color: ColorPalette.primary),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                widget.footnote,
                style: _style(13, FontWeight.w400, ColorPalette.gray600),
              ),
              const SizedBox(height: 16),
              HkPrimaryButton(
                label: s.subPaySubmit,
                onPressed: _submitting ? null : _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

TextStyle _style(
  double size, [
  FontWeight weight = FontWeight.w500,
  Color color = ColorPalette.gray800,
]) =>
    GoogleFonts.notoSansBengali(
      fontSize: size,
      fontWeight: weight,
      color: color,
    );
