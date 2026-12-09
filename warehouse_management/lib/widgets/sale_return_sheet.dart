import 'package:flutter/material.dart';
import 'package:wavezly/models/sale.dart';
import 'package:wavezly/screens/reports/report_common.dart';
import 'package:wavezly/services/sale_return_service.dart';

/// Bottom sheet to take back items from a sale (বিক্রি ফেরত).
/// Pops with the refunded amount when a return is saved.
class SaleReturnSheet extends StatefulWidget {
  const SaleReturnSheet({super.key, required this.sale});

  final Sale sale;

  static Future<double?> show(BuildContext context, Sale sale) {
    return showModalBottomSheet<double>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) => SaleReturnSheet(sale: sale),
    );
  }

  @override
  State<SaleReturnSheet> createState() => _SaleReturnSheetState();
}

class _SaleReturnSheetState extends State<SaleReturnSheet> {
  final SaleReturnService _service = SaleReturnService();
  final TextEditingController _noteController = TextEditingController();
  final Map<String, int> _quantities = {};

  List<ReturnableSaleItem> _items = const [];
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final items = await _service.getReturnableItems(widget.sale);
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'পণ্যের তালিকা লোড করা যায়নি';
      });
    }
  }

  double get _refund => _items.fold<double>(
        0,
        (sum, item) => sum + (_quantities[item.id] ?? 0) * item.unitPrice,
      );

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final amount = await _service.createReturn(
        sale: widget.sale,
        items: _items,
        quantities: _quantities,
        note: _noteController.text,
      );
      if (!mounted) return;
      Navigator.of(context).pop(amount);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final sale = widget.sale;
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 8, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'বিক্রি ফেরত',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: ReportColors.text,
                          ),
                        ),
                        Text(
                          [
                            sale.saleNumber ?? '',
                            if ((sale.customerName ?? '').trim().isNotEmpty)
                              sale.customerName!.trim(),
                            ReportFormat.currency(sale.totalAmount ?? 0),
                          ].where((s) => s.isNotEmpty).join(' • '),
                          style: const TextStyle(
                            fontSize: 12,
                            color: ReportColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'বন্ধ করুন',
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Flexible(child: _buildBody()),
            if (!_loading && _items.isNotEmpty) _buildFooter(),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(40),
        child: Center(
          child: CircularProgressIndicator(color: ReportColors.blue),
        ),
      );
    }
    if (_error != null || _items.isEmpty) {
      return ReportEmptyState(
        icon: Icons.assignment_return_outlined,
        message: _error ??
            'এই বিক্রিতে ফেরত নেওয়ার মতো কোনো পণ্য নেই\n'
                '(দ্রুত বিক্রি বা আগেই সব ফেরত নেওয়া হয়েছে)',
      );
    }
    return ListView.separated(
      shrinkWrap: true,
      padding: const EdgeInsets.symmetric(vertical: 4),
      itemCount: _items.length,
      separatorBuilder: (_, __) => const Divider(height: 1, indent: 20),
      itemBuilder: (context, index) {
        final item = _items[index];
        final qty = _quantities[item.id] ?? 0;
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.productName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: ReportColors.text,
                      ),
                    ),
                    Text(
                      '${ReportFormat.currency(item.unitPrice)} × '
                      'সর্বোচ্চ ${ReportFormat.digits(item.quantity.toString())}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: ReportColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'কমান',
                icon: const Icon(Icons.remove_circle_outline),
                onPressed: qty > 0
                    ? () => setState(() => _quantities[item.id] = qty - 1)
                    : null,
              ),
              SizedBox(
                width: 28,
                child: Text(
                  ReportFormat.digits(qty.toString()),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'বাড়ান',
                icon: const Icon(Icons.add_circle_outline),
                color: ReportColors.blue,
                onPressed: qty < item.quantity
                    ? () => setState(() => _quantities[item.id] = qty + 1)
                    : null,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFooter() {
    final refund = _refund;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _noteController,
              decoration: const InputDecoration(
                labelText: 'নোট (ঐচ্ছিক)',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'ফেরত টাকা',
                    style: TextStyle(color: ReportColors.muted),
                  ),
                ),
                Text(
                  ReportFormat.currency(refund),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: ReportColors.red,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: refund > 0 && !_saving ? _save : null,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.assignment_return_outlined),
              label: const Text('ফেরত নিন'),
              style: FilledButton.styleFrom(
                backgroundColor: ReportColors.red,
                minimumSize: const Size.fromHeight(48),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
