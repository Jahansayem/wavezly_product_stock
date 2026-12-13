import 'package:flutter_test/flutter_test.dart';
import 'package:wavezly/services/onboarding_progress_service.dart';

void main() {
  test('percent is the share of the six steps done', () {
    expect(const OnboardingProgress({}).percent, 0);
    expect(
      const OnboardingProgress({OnboardingStep.firstProduct}).percent,
      17,
    );
    expect(
      const OnboardingProgress(
              {OnboardingStep.firstProduct, OnboardingStep.backup},)
          .percent,
      33,
    );
  });

  test('complete (card hidden) only when every step is done', () {
    final all = OnboardingStep.values.toSet();
    expect(OnboardingProgress(all).percent, 100);
    expect(OnboardingProgress(all).isComplete, isTrue);
    expect(OnboardingProgress(all).remaining, isEmpty);
    final five = {...all}..remove(OnboardingStep.shopProfile);
    expect(OnboardingProgress(five).isComplete, isFalse);
    expect(OnboardingProgress(five).remaining, [OnboardingStep.shopProfile]);
  });

  test('remaining steps keep the carousel order', () {
    const p = OnboardingProgress({OnboardingStep.firstSale});
    expect(p.remaining, [
      OnboardingStep.trainingCall,
      OnboardingStep.firstProduct,
      OnboardingStep.firstDue,
      OnboardingStep.shopProfile,
      OnboardingStep.backup,
    ]);
  });
}
