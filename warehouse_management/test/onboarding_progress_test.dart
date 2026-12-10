import 'package:flutter_test/flutter_test.dart';
import 'package:wavezly/services/onboarding_progress_service.dart';

void main() {
  test('percent is the share of the five steps done', () {
    expect(const OnboardingProgress({}).percent, 0);
    expect(
      const OnboardingProgress({OnboardingStep.firstProduct}).percent,
      20,
    );
    expect(
      const OnboardingProgress(
              {OnboardingStep.firstProduct, OnboardingStep.backup},)
          .percent,
      40,
    );
  });

  test('complete (card hidden) only when every step is done', () {
    final all = OnboardingStep.values.toSet();
    expect(OnboardingProgress(all).percent, 100);
    expect(OnboardingProgress(all).isComplete, isTrue);
    expect(OnboardingProgress(all).remaining, isEmpty);
    final four = {...all}..remove(OnboardingStep.shopProfile);
    expect(OnboardingProgress(four).isComplete, isFalse);
    expect(OnboardingProgress(four).remaining, [OnboardingStep.shopProfile]);
  });

  test('remaining steps keep the carousel order', () {
    const p = OnboardingProgress({OnboardingStep.firstSale});
    expect(p.remaining, [
      OnboardingStep.firstProduct,
      OnboardingStep.firstDue,
      OnboardingStep.shopProfile,
      OnboardingStep.backup,
    ]);
  });
}
