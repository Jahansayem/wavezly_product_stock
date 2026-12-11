import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/screens/marketing/sms_recipient.dart';
import 'package:wavezly/utils/number_formatter.dart';

const _primary = Color(0xFF2563EB);
const _onSurface = Color(0xFF191C1E);
const _onSurfaceVariant = Color(0xFF434655);
const _outline = Color(0xFFC3C6D7);
const _dueColor = Color(0xFFDC2626);

/// Multi-select bottom sheet over [candidates]. Returns the chosen ones, or
/// null when dismissed.
Future<List<SmsRecipient>?> showSmsRecipientPicker({
  required BuildContext context,
  required String title,
  required List<SmsRecipient> candidates,
  required Set<String> initiallySelected,
  bool showDue = false,
}) {
  return showModalBottomSheet<List<SmsRecipient>>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => FractionallySizedBox(
      heightFactor: 0.85,
      child: _RecipientPickerSheet(
        title: title,
        candidates: candidates,
        initiallySelected: initiallySelected,
        showDue: showDue,
      ),
    ),
  );
}

class _RecipientPickerSheet extends StatefulWidget {
  const _RecipientPickerSheet({
    required this.title,
    required this.candidates,
    required this.initiallySelected,
    required this.showDue,
  });

  final String title;
  final List<SmsRecipient> candidates;
  final Set<String> initiallySelected;
  final bool showDue;

  @override
  State<_RecipientPickerSheet> createState() => _RecipientPickerSheetState();
}

class _RecipientPickerSheetState extends State<_RecipientPickerSheet> {
  final _search = TextEditingController();
  late final Set<String> _selected = widget.candidates
      .map((c) => c.phone)
      .where(widget.initiallySelected.contains)
      .toSet();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<SmsRecipient> get _visible {
    final q = _search.text.trim().toLowerCase();
    if (q.isEmpty) return widget.candidates;
    final digits =
        NumberFormatter.bengaliToEnglish(q).replaceAll(RegExp(r'\D'), '');
    return widget.candidates.where((c) {
      return (c.name ?? '').toLowerCase().contains(q) ||
          (digits.isNotEmpty && c.phone.contains(digits));
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final visible = _visible;
    final allVisibleSelected =
        visible.isNotEmpty && visible.every((c) => _selected.contains(c.phone));

    return SafeArea(
      top: false,
      child: Column(
        children: [
          const SizedBox(height: 8),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: _outline,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.title,
                    style: GoogleFonts.notoSansBengali(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: _onSurface,
                    ),
                  ),
                ),
                if (visible.isNotEmpty)
                  TextButton(
                    onPressed: () => setState(() {
                      if (allVisibleSelected) {
                        _selected.removeAll(visible.map((c) => c.phone));
                      } else {
                        _selected.addAll(visible.map((c) => c.phone));
                      }
                    }),
                    child: Text(
                      allVisibleSelected
                          ? s.cancel
                          : '${s.selectAll} (${NumberFormatter.formatIntToBengali(visible.length)})',
                      style: GoogleFonts.notoSansBengali(
                        fontWeight: FontWeight.w600,
                        color: _primary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: s.searchNameOrNumber,
                prefixIcon: const Icon(Icons.search),
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: _outline),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: visible.isEmpty
                ? Center(
                    child: Text(
                      s.noContactsWithPhone,
                      style: GoogleFonts.notoSansBengali(color: _onSurfaceVariant),
                    ),
                  )
                : ListView.builder(
                    itemCount: visible.length,
                    itemBuilder: (context, i) {
                      final c = visible[i];
                      final selected = _selected.contains(c.phone);
                      final due = c.due ?? 0;
                      return CheckboxListTile(
                        value: selected,
                        activeColor: _primary,
                        controlAffinity: ListTileControlAffinity.leading,
                        onChanged: (v) => setState(() {
                          v == true
                              ? _selected.add(c.phone)
                              : _selected.remove(c.phone);
                        }),
                        title: Text(
                          c.label,
                          style: GoogleFonts.notoSansBengali(
                            fontWeight: FontWeight.w600,
                            color: _onSurface,
                          ),
                        ),
                        subtitle: Text(
                          NumberFormatter.englishToBengali(c.phone),
                          style: GoogleFonts.notoSansBengali(
                            color: _onSurfaceVariant,
                          ),
                        ),
                        secondary: widget.showDue && due > 0
                            ? Text(
                                formatTaka(due),
                                style: GoogleFonts.notoSansBengali(
                                  fontWeight: FontWeight.w600,
                                  color: _dueColor,
                                ),
                              )
                            : null,
                      );
                    },
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => Navigator.pop(
                  context,
                  widget.candidates
                      .where((c) => _selected.contains(c.phone))
                      .toList(),
                ),
                child: Text(
                  '${s.done} (${NumberFormatter.formatIntToBengali(_selected.length)})',
                  style: GoogleFonts.notoSansBengali(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
