import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wavezly/models/subscription_purchase.dart';
import 'package:wavezly/services/subscription_purchase_service.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/number_formatter.dart';

/// What the payment screen sells: a subscription plan or an SMS pack.
class PurchasableItem {
  const PurchasableItem({
    required this.id,
    required this.titleBn,
    required this.priceBdt,
    this.descriptionBn,
  });

  final String id;
  final String titleBn;
  final num priceBdt;
  final String? descriptionBn;
}

/// Sends the payment request for the chosen channel and transaction id.
typedef PaymentRequestSubmitter = Future<void> Function(
  SubscriptionPaymentChannel channel,
  String transactionId,
);

/// Manual payment (bKash/Nagad Send Money + transaction id) for any
/// [PurchasableItem]. Pops with `true` once the request is submitted.
class SubscriptionPaymentScreen extends StatefulWidget {
  /// Pays for a subscription plan through [gateway].
  SubscriptionPaymentScreen({
    super.key,
    required SubscriptionPlan plan,
    required this.channels,
    required SubscriptionPurchaseGateway gateway,
  })  : item = PurchasableItem(
          id: plan.id,
          titleBn: plan.titleBn,
          priceBdt: plan.priceBdt,
          descriptionBn: plan.descriptionBn,
        ),
        onSubmit = ((channel, transactionId) => gateway.submitRequest(
              plan: plan,
              channel: channel,
              transactionId: transactionId,
            )),
        footnote = 'আপনার পেমেন্ট যাচাই হওয়ার পর সাবস্ক্রিপশন চালু হবে।';

  /// Pays for any other item, such as an SMS pack.
  const SubscriptionPaymentScreen.generic({
    super.key,
    required this.item,
    required this.channels,
    required this.onSubmit,
    required this.footnote,
  });

  final PurchasableItem item;
  final List<SubscriptionPaymentChannel> channels;
  final PaymentRequestSubmitter onSubmit;

  /// Shown under the transaction id field: what happens after approval.
  final String footnote;

  @override
  State<SubscriptionPaymentScreen> createState() =>
      _SubscriptionPaymentScreenState();
}

class _SubscriptionPaymentScreenState extends State<SubscriptionPaymentScreen> {
  final TextEditingController _transactionIdController =
      TextEditingController();
  SubscriptionPaymentChannel? _selectedChannel;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _selectedChannel = widget.channels.isEmpty ? null : widget.channels.first;
  }

  @override
  void dispose() {
    _transactionIdController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final transactionId = _transactionIdController.text.trim();
    if (_selectedChannel == null || transactionId.isEmpty) {
      _showMessage('পেমেন্ট মাধ্যম এবং ট্রানজেকশন আইডি দিন।');
      return;
    }
    setState(() => _isSubmitting = true);
    try {
      await widget.onSubmit(_selectedChannel!, transactionId);
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      _showMessage(
        'রিকোয়েস্ট পাঠানো যায়নি। ট্রানজেকশন আইডি যাচাই করে আবার চেষ্টা করুন।',
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ColorPalette.nileBlue,
        content: Text(message, style: _style(color: Colors.white)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ColorPalette.canvas,
      appBar: AppBar(
        backgroundColor: ColorPalette.appBarStart,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'পেমেন্ট তথ্য',
          style: _style(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: Colors.black,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _SelectedPlanCard(item: widget.item),
          const SizedBox(height: 18),
          Text(
            'পেমেন্ট মাধ্যম বেছে নিন',
            style: _style(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          for (final channel in widget.channels)
            _ChannelTile(
              channel: channel,
              selected: channel.id == _selectedChannel?.id,
              onTap: () => setState(() => _selectedChannel = channel),
            ),
          if (_selectedChannel != null) ...[
            const SizedBox(height: 12),
            _PaymentInstructions(channel: _selectedChannel!),
          ],
          const SizedBox(height: 20),
          Text(
            'ট্রানজেকশন আইডি',
            style: _style(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _transactionIdController,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(
              hintText: 'যেমন: 9CF2A7D8XY',
              hintStyle: _style(color: ColorPalette.gray400),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: ColorPalette.gray300),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: ColorPalette.gray300),
              ),
            ),
            style: _style(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          Text(
            'আপনার পেমেন্ট যাচাই হওয়ার পর সাবস্ক্রিপশন চালু হবে।',
            style: _style(fontSize: 13, color: ColorPalette.gray600),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          child: ElevatedButton(
            onPressed: _isSubmitting ? null : _submit,
            style: ElevatedButton.styleFrom(
              backgroundColor: ColorPalette.appBarStart,
              foregroundColor: Colors.black,
              disabledBackgroundColor: ColorPalette.gray300,
              minimumSize: const Size(double.infinity, 54),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: _isSubmitting
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    'পেমেন্ট রিকোয়েস্ট পাঠান',
                    style: _style(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.black,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _SelectedPlanCard extends StatelessWidget {
  const _SelectedPlanCard({required this.item});

  final PurchasableItem item;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ColorPalette.appBarStart, width: 2),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              item.titleBn,
              style: _style(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ),
          Text(
            formatTaka(item.priceBdt),
            style: _style(fontSize: 20, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _ChannelTile extends StatelessWidget {
  const _ChannelTile({
    required this.channel,
    required this.selected,
    required this.onTap,
  });

  final SubscriptionPaymentChannel channel;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? ColorPalette.appBarStart : ColorPalette.gray200,
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: selected ? ColorPalette.amber600 : ColorPalette.gray400,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  channel.labelBn,
                  style: _style(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                channel.accountNumber,
                style: _style(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PaymentInstructions extends StatelessWidget {
  const _PaymentInstructions({required this.channel});

  final SubscriptionPaymentChannel channel;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ColorPalette.yellow50,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${channel.accountNumber} নম্বরে Send Money করুন',
                  style: _style(fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                tooltip: 'নম্বর কপি করুন',
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: channel.accountNumber));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('নম্বর কপি করা হয়েছে')),
                  );
                },
                icon: const Icon(Icons.copy_rounded, size: 20),
              ),
            ],
          ),
          if ((channel.instructionsBn ?? '').trim().isNotEmpty)
            Text(
              channel.instructionsBn!,
              style: _style(fontSize: 13, color: ColorPalette.gray700),
            ),
        ],
      ),
    );
  }
}

TextStyle _style({
  double fontSize = 14,
  FontWeight fontWeight = FontWeight.w500,
  Color color = ColorPalette.gray800,
}) {
  return GoogleFonts.hindSiliguri(
    fontSize: fontSize,
    fontWeight: fontWeight,
    color: color,
  );
}
