import 'package:flutter/material.dart';
import 'package:wavezly/features/tour/tours.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/screens/training/training_videos_tab.dart';
import 'package:wavezly/widgets/hk/hk_icon.dart';

/// গাইডলাইন: the four guided tours. Each opens the real screen and walks
/// through it in practice mode (the report tour only reads).
class TrainingGuidesTab extends StatelessWidget {
  const TrainingGuidesTab({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.maybeOf(context);
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: TrainingTour.values.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, i) {
        final tour = TrainingTour.values[i];
        final def = tour.definition(s);
        return TrainingRowCard(
          leading: Center(child: HkIcon(def.icon, size: 40)),
          title: def.title,
          onTap: () => startTrainingTour(context, tour),
        );
      },
    );
  }
}
