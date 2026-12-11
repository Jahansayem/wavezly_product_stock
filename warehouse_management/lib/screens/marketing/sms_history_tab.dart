import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/services/sms_marketing_service.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/number_formatter.dart';

const _onSurface = Color(0xFF191C1E);
const _onSurfaceVariant = Color(0xFF434655);

/// ম্যাসেজ হিস্টোরি: the shop's sent SMS, newest first, paged.
class SmsHistoryTab extends StatefulWidget {
  const SmsHistoryTab({super.key, required this.service});

  final SmsMarketingService service;

  @override
  State<SmsHistoryTab> createState() => SmsHistoryTabState();
}

class SmsHistoryTabState extends State<SmsHistoryTab>
    with AutomaticKeepAliveClientMixin {
  static const _pageSize = 30;

  final _scroll = ScrollController();
  final List<SmsLogEntry> _entries = [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  bool _failed = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 300) {
        _loadMore();
      }
    });
    refresh();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Reloads from the newest entry; the SMS tab calls it after a send.
  Future<void> refresh() async {
    setState(() {
      _loading = _entries.isEmpty;
      _failed = false;
    });
    try {
      final page = await widget.service.getLogs(limit: _pageSize);
      if (!mounted) return;
      setState(() {
        _entries
          ..clear()
          ..addAll(page);
        _hasMore = page.length == _pageSize;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore || _entries.isEmpty) return;
    setState(() => _loadingMore = true);
    try {
      final page = await widget.service.getLogs(
        limit: _pageSize,
        before: _entries.last.createdAt,
      );
      if (!mounted) return;
      setState(() {
        _entries.addAll(page);
        _hasMore = page.length == _pageSize;
      });
    } catch (_) {
      // Keep what is shown; the next scroll tries again.
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final s = AppStrings.of(context);

    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_failed || _entries.isEmpty) {
      return RefreshIndicator(
        onRefresh: refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 120),
            Icon(
              _failed ? Icons.cloud_off_rounded : Icons.sms_outlined,
              size: 48,
              color: ColorPalette.slate400,
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Text(
                _failed ? s.smsHistoryLoadFailed : s.noSmsHistory,
                textAlign: TextAlign.center,
                style: GoogleFonts.notoSansBengali(
                  fontSize: 15,
                  color: _onSurfaceVariant,
                ),
              ),
            ),
            if (_failed)
              Center(
                child: TextButton(onPressed: refresh, child: Text(s.tryAgain)),
              ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: refresh,
      child: ListView.separated(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: _entries.length + (_loadingMore ? 1 : 0),
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, i) {
          if (i >= _entries.length) {
            return const Padding(
              padding: EdgeInsets.all(12),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          return _LogCard(entry: _entries[i]);
        },
      ),
    );
  }
}

class _LogCard extends StatelessWidget {
  const _LogCard({required this.entry});

  final SmsLogEntry entry;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final name = entry.name?.trim() ?? '';
    final d = entry.createdAt;
    final time =
        '${NumberFormatter.formatBanglaDate(d)} ${NumberFormatter.englishToBengali('${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}')}';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: ColorPalette.slate200.withValues(alpha: 0.6),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  name.isEmpty
                      ? NumberFormatter.englishToBengali(entry.phone)
                      : '$name (${NumberFormatter.englishToBengali(entry.phone)})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.notoSansBengali(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: _onSurface,
                  ),
                ),
              ),
              _StatusPill(sent: entry.sent, label: entry.sent ? s.smsSent : s.smsFailed),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            entry.message,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.notoSansBengali(
              fontSize: 13,
              color: _onSurfaceVariant,
            ),
          ),
          if (!entry.sent && (entry.error ?? '').isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              entry.error!,
              style: GoogleFonts.notoSansBengali(
                fontSize: 12,
                color: ColorPalette.red600,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            '$time • ${formatCount(entry.segments, unit: s.smsUnit)}',
            style: GoogleFonts.notoSansBengali(
              fontSize: 12,
              color: ColorPalette.slate500,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.sent, required this.label});

  final bool sent;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: sent ? const Color(0xFFDCFCE7) : const Color(0xFFFEE2E2),
        borderRadius: BorderRadius.circular(100),
      ),
      child: Text(
        label,
        style: GoogleFonts.notoSansBengali(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: sent ? ColorPalette.green600 : ColorPalette.red600,
        ),
      ),
    );
  }
}
