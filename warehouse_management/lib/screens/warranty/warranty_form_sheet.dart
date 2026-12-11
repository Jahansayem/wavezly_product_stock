import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/models/customer.dart';
import 'package:wavezly/models/product.dart';
import 'package:wavezly/models/warranty.dart';
import 'package:wavezly/services/customer_service.dart';
import 'package:wavezly/services/product_service.dart';
import 'package:wavezly/services/warranty_service.dart';
import 'package:wavezly/utils/color_palette.dart';

const _sheetShape = RoundedRectangleBorder(
  borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
);

/// Opens the claim note sheet. Resolves to true when a claim was saved.
Future<bool?> showWarrantyClaimSheet(BuildContext context, Warranty warranty) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: ColorPalette.white,
    shape: _sheetShape,
    builder: (_) => _ClaimSheet(warranty: warranty),
  );
}

/// Opens the manual "add warranty" form. Resolves to true when saved.
Future<bool?> showWarrantyFormSheet(
  BuildContext context, {
  String? productId,
  String? productName,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: ColorPalette.white,
    shape: _sheetShape,
    builder: (_) => _WarrantyFormSheet(
      initialProductId: productId,
      initialProductName: productName,
    ),
  );
}

// ---------------------------------------------------------------- shared

Widget _handle() => Center(
      child: Container(
        width: 40,
        height: 4,
        margin: const EdgeInsets.only(top: 8, bottom: 12),
        decoration: BoxDecoration(
          color: ColorPalette.slate200,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );

Widget _title(String text) => Text(
      text,
      style: GoogleFonts.notoSansBengali(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: ColorPalette.slate900,
      ),
    );

InputDecoration _decoration(String label, {Widget? suffix, Widget? prefix}) =>
    InputDecoration(
      labelText: label,
      labelStyle: GoogleFonts.notoSansBengali(color: ColorPalette.slate600),
      isDense: true,
      suffixIcon: suffix,
      prefixIcon: prefix,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: ColorPalette.slate200),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
    );

Widget _primaryButton(String label, VoidCallback? onPressed, {bool busy = false}) {
  return SizedBox(
    width: double.infinity,
    height: 50,
    child: ElevatedButton(
      onPressed: busy ? null : onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: ColorPalette.tealAccent,
        foregroundColor: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: busy
          ? const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            )
          : Text(
              label,
              style: GoogleFonts.notoSansBengali(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
    ),
  );
}

// ------------------------------------------------------------ claim sheet

class _ClaimSheet extends StatefulWidget {
  const _ClaimSheet({required this.warranty});

  final Warranty warranty;

  @override
  State<_ClaimSheet> createState() => _ClaimSheetState();
}

class _ClaimSheetState extends State<_ClaimSheet> {
  final TextEditingController _note = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_note.text.trim().isEmpty) return;
    setState(() => _saving = true);
    try {
      await WarrantyService().claim(widget.warranty, _note.text);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final w = widget.warranty;
    final previous = w.claimNotes?.trim() ?? '';
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        bottom: MediaQuery.viewInsetsOf(context).bottom +
            MediaQuery.paddingOf(context).bottom +
            16,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            _handle(),
            _title(s.warrantyClaimTitle),
            const SizedBox(height: 4),
            Text(
              [
                w.productName,
                if ((w.serial ?? '').isNotEmpty) 'SN: ${w.serial}',
                if ((w.customerName ?? '').isNotEmpty) w.customerName!,
              ].join(' • '),
              style: GoogleFonts.notoSansBengali(
                fontSize: 14,
                color: ColorPalette.slate600,
              ),
            ),
            if (previous.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                s.warrantyPreviousClaims,
                style: GoogleFonts.notoSansBengali(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: ColorPalette.slate900,
                ),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: ColorPalette.gray100,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  previous,
                  style: GoogleFonts.notoSansBengali(
                    fontSize: 13,
                    color: ColorPalette.slate600,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            TextField(
              controller: _note,
              autofocus: true,
              maxLines: 4,
              minLines: 3,
              onChanged: (_) => setState(() {}),
              style: GoogleFonts.notoSansBengali(fontSize: 15),
              decoration: _decoration(s.warrantyClaimNoteHint),
            ),
            const SizedBox(height: 16),
            _primaryButton(
              s.save,
              _note.text.trim().isEmpty ? null : _save,
              busy: _saving,
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------- add form

class _WarrantyFormSheet extends StatefulWidget {
  const _WarrantyFormSheet({this.initialProductId, this.initialProductName});

  final String? initialProductId;
  final String? initialProductName;

  @override
  State<_WarrantyFormSheet> createState() => _WarrantyFormSheetState();
}

class _WarrantyFormSheetState extends State<_WarrantyFormSheet> {
  final TextEditingController _productName = TextEditingController();
  final TextEditingController _serial = TextEditingController();
  final TextEditingController _customerName = TextEditingController();
  final TextEditingController _customerPhone = TextEditingController();
  final TextEditingController _duration = TextEditingController(text: '12');

  String? _productId;
  String _unit = WarrantyPeriodUnit.month;
  DateTime _soldAt = DateTime.now();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialProductId != null) {
      _productId = widget.initialProductId;
      _productName.text = widget.initialProductName ?? '';
      ProductService().getProductById(widget.initialProductId!).then((p) {
        if (p != null && mounted) _applyProduct(p);
      }).catchError((_) {});
    }
  }

  @override
  void dispose() {
    _productName.dispose();
    _serial.dispose();
    _customerName.dispose();
    _customerPhone.dispose();
    _duration.dispose();
    super.dispose();
  }

  void _applyProduct(Product p) {
    setState(() {
      _productId = p.id;
      _productName.text = p.name ?? '';
      if (p.hasWarranty) {
        _duration.text = '${p.warrantyDuration}';
        _unit = p.warrantyUnit ?? WarrantyPeriodUnit.month;
      }
      if (_serial.text.isEmpty && (p.serialNumber ?? '').isNotEmpty) {
        _serial.text = p.serialNumber!;
      }
    });
  }

  Future<void> _pickProduct() async {
    final picked = await showModalBottomSheet<Product>(
      context: context,
      isScrollControlled: true,
      backgroundColor: ColorPalette.white,
      shape: _sheetShape,
      builder: (_) => const _ProductPickerSheet(),
    );
    if (picked != null && mounted) _applyProduct(picked);
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _soldAt,
      firstDate: DateTime(2015),
      lastDate: DateTime(now.year, now.month, now.day),
    );
    if (picked != null && mounted) setState(() => _soldAt = picked);
  }

  bool get _valid =>
      _productName.text.trim().isNotEmpty &&
      (int.tryParse(_duration.text.trim()) ?? 0) > 0;

  /// Links the warranty to a saved customer when the phone matches one.
  Future<Customer?> _matchCustomer(String phone) async {
    if (phone.isEmpty) return null;
    try {
      final found = await CustomerService().searchCustomers(phone);
      for (final c in found) {
        if ((c.phone ?? '').replaceAll(RegExp(r'\D'), '') ==
            phone.replaceAll(RegExp(r'\D'), '')) {
          return c;
        }
      }
    } catch (_) {}
    return null;
  }

  Future<void> _save() async {
    if (!_valid) return;
    setState(() => _saving = true);
    try {
      final phone = _customerPhone.text.trim();
      final customer = await _matchCustomer(phone);
      var name = _customerName.text.trim();
      if (name.isEmpty) name = customer?.name ?? '';
      await WarrantyService().addManual(
        productId: _productId,
        productName: _productName.text.trim(),
        period: WarrantyPeriod(int.parse(_duration.text.trim()), _unit),
        soldAt: _soldAt,
        serial: _serial.text,
        customerId: customer?.id,
        customerName: name,
        customerPhone: phone,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final style = GoogleFonts.notoSansBengali(fontSize: 15);
    const gap = SizedBox(height: 12);
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        bottom: MediaQuery.viewInsetsOf(context).bottom +
            MediaQuery.paddingOf(context).bottom +
            16,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            _handle(),
            _title(s.warrantyAdd.replaceFirst('+ ', '')),
            const SizedBox(height: 16),
            // Product: pick from stock or type a name
            TextField(
              controller: _productName,
              style: style,
              onChanged: (_) => setState(() => _productId = null),
              decoration: _decoration(
                s.selectProduct,
                prefix: const Icon(Icons.inventory_2_outlined),
                suffix: IconButton(
                  icon: const Icon(Icons.list_alt),
                  onPressed: _pickProduct,
                ),
              ),
            ),
            gap,
            TextField(
              controller: _serial,
              style: style,
              decoration: _decoration('${s.warrantySerial} (${s.optional})'),
            ),
            gap,
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _duration,
                    style: style,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setState(() {}),
                    decoration: _decoration(s.warrantyDuration),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _unit,
                    decoration: _decoration(''),
                    style: style.copyWith(color: ColorPalette.slate900),
                    items: WarrantyPeriodUnit.values
                        .map((u) => DropdownMenuItem(
                              value: u,
                              child: Text(WarrantyPeriodUnit.label(u)),
                            ))
                        .toList(),
                    onChanged: (u) => setState(() => _unit = u ?? _unit),
                  ),
                ),
              ],
            ),
            gap,
            InkWell(
              onTap: _pickDate,
              borderRadius: BorderRadius.circular(12),
              child: InputDecorator(
                decoration: _decoration(
                  s.warrantySoldOn,
                  prefix: const Icon(Icons.calendar_today_outlined),
                ),
                child: Text(
                  DateFormat('dd MMMM, y', s.isEnglish ? 'en' : 'bn')
                      .format(_soldAt),
                  style: style,
                ),
              ),
            ),
            gap,
            TextField(
              controller: _customerName,
              style: style,
              decoration: _decoration(
                '${s.warrantyCustomerName} (${s.optional})',
                prefix: const Icon(Icons.person_outline),
              ),
            ),
            gap,
            TextField(
              controller: _customerPhone,
              style: style,
              keyboardType: TextInputType.phone,
              decoration: _decoration(
                '${s.warrantyCustomerPhone} (${s.optional})',
                prefix: const Icon(Icons.phone_outlined),
              ),
            ),
            const SizedBox(height: 20),
            _primaryButton(s.save, _valid ? _save : null, busy: _saving),
          ],
        ),
      ),
    );
  }
}

/// Product list with a name search; returns the picked [Product].
class _ProductPickerSheet extends StatefulWidget {
  const _ProductPickerSheet();

  @override
  State<_ProductPickerSheet> createState() => _ProductPickerSheetState();
}

class _ProductPickerSheetState extends State<_ProductPickerSheet> {
  late final Future<List<Product>> _products =
      ProductService().getAllProductsLocalOnly().first;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final media = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: SizedBox(
        height: media.size.height * 0.75,
        child: Column(
          children: [
            _handle(),
            _title(s.selectProduct),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                onChanged: (v) =>
                    setState(() => _query = v.trim().toLowerCase()),
                style: GoogleFonts.notoSansBengali(fontSize: 14),
                decoration: _decoration(
                  s.searchByProductName,
                  prefix: const Icon(Icons.search, size: 20),
                ),
              ),
            ),
            Expanded(
              child: FutureBuilder<List<Product>>(
                future: _products,
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const Center(
                      child: CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(
                          ColorPalette.tealAccent,
                        ),
                      ),
                    );
                  }
                  final products = snapshot.data!
                      .where((p) => p.id != null)
                      .where((p) =>
                          _query.isEmpty ||
                          (p.name ?? '').toLowerCase().contains(_query))
                      .toList()
                    // Products with a warranty set come first.
                    ..sort((a, b) {
                      if (a.hasWarranty != b.hasWarranty) {
                        return a.hasWarranty ? -1 : 1;
                      }
                      return (a.name ?? '').compareTo(b.name ?? '');
                    });
                  return ListView.builder(
                    itemCount: products.length,
                    itemBuilder: (context, i) {
                      final p = products[i];
                      return ListTile(
                        title: Text(p.name ?? '',
                            style: GoogleFonts.notoSansBengali(fontSize: 15)),
                        trailing: p.hasWarranty
                            ? const Icon(Icons.verified,
                                size: 18, color: ColorPalette.fuchsia600)
                            : null,
                        onTap: () => Navigator.pop(context, p),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
