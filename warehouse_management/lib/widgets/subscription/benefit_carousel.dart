import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/widgets/hk/hk_icon.dart';

/// The banner on the subscription screen: five yellow slides, each one
/// Halkhata benefit with an illustration. 101dp tall (grows with the font
/// size), radius 8, 1dp border, dots at the bottom; turns every 4 seconds.
class SubscriptionBenefitCarousel extends StatefulWidget {
  const SubscriptionBenefitCarousel({super.key, this.autoPlay = true});

  /// Off in tests that do not want a running timer.
  final bool autoPlay;

  static const Duration interval = Duration(seconds: 4);
  static const Color fill = Color(0xFFFFD233);

  @override
  State<SubscriptionBenefitCarousel> createState() =>
      _SubscriptionBenefitCarouselState();
}

class _SubscriptionBenefitCarouselState
    extends State<SubscriptionBenefitCarousel> {
  final PageController _controller = PageController();
  Timer? _timer;
  int _page = 0;

  static const int _count = 5;

  @override
  void initState() {
    super.initState();
    if (widget.autoPlay) {
      _timer = Timer.periodic(SubscriptionBenefitCarousel.interval, (_) {
        if (!_controller.hasClients) return;
        final next = (_page + 1) % _count;
        if (next == 0) {
          _controller.jumpToPage(0);
        } else {
          _controller.animateToPage(
            next,
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.maybeOf(context);
    final slides = [
      (HkIcons.dueLedger, s.subBenefit1Title, s.subBenefit1Body),
      (HkIcons.website, s.subBenefit2Title, s.subBenefit2Body),
      (HkIcons.stock, s.subBenefit3Title, s.subBenefit3Body),
      (HkIcons.backup, s.subBenefit4Title, s.subBenefit4Body),
      (HkIcons.liveChat, s.subBenefit5Title, s.subBenefit5Body),
    ];
    final height = HkSize.grow(MediaQuery.textScalerOf(context), 101, 44);

    return Container(
      height: height,
      decoration: BoxDecoration(
        color: SubscriptionBenefitCarousel.fill,
        borderRadius: BorderRadius.circular(HkRadius.card),
        border: Border.all(color: ColorPalette.gray200),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          PageView.builder(
            controller: _controller,
            itemCount: _count,
            onPageChanged: (page) => setState(() => _page = page),
            itemBuilder: (_, i) => _Slide(
              icon: slides[i].$1,
              title: slides[i].$2,
              body: slides[i].$3,
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 6,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < _count; i++)
                  Container(
                    width: 6,
                    height: 6,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i == _page
                          ? ColorPalette.gray800
                          : ColorPalette.surface,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Slide extends StatelessWidget {
  const _Slide({required this.icon, required this.title, required this.body});

  final HkIcons icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.notoSansBengali(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: ColorPalette.gray900,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  body,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.notoSansBengali(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: ColorPalette.gray800,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          HkIcon(icon, size: 64),
        ],
      ),
    );
  }
}
