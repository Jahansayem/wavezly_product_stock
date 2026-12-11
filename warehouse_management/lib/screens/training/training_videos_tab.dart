import 'package:flutter/material.dart';

/// ট্রেনিং ভিডিও tab (filled in by F15c part 2).
class TrainingVideosTab extends StatelessWidget {
  const TrainingVideosTab({super.key, this.onOpenCallTab});

  /// Switches the training screen to the প্রশিক্ষণ কল tab.
  final VoidCallback? onOpenCallTab;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
