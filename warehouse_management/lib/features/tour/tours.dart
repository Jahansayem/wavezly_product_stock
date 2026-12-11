import 'package:flutter/material.dart';
import 'package:wavezly/features/tour/tour_controller.dart';
import 'package:wavezly/features/tour/tour_dialogs.dart';
import 'package:wavezly/features/tour/tour_step.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/models/app_permission.dart';
import 'package:wavezly/screens/bakirkhata.dart';
import 'package:wavezly/screens/product_list_screen.dart';
import 'package:wavezly/screens/reports_page.dart';
import 'package:wavezly/screens/sales_screen.dart';
import 'package:wavezly/widgets/hk/hk_icons.dart';
import 'package:wavezly/widgets/permission_gate.dart';

/// The four গাইডলাইন tours.
enum TrainingTour { addProduct, sell, due, report }

extension TrainingTourInfo on TrainingTour {
  /// The tour's definition, in the app's language.
  TourDefinition definition(AppStrings s) => switch (this) {
        TrainingTour.addProduct => TourDefinition(
            id: 'add_product',
            icon: HkIcons.productList,
            title: s.tourProductTitle,
            description: s.tourProductDesc,
            startLabel: s.tourProductStart,
            steps: [
              TourStep(targetId: TourIds.productAdd, text: s.tourProductStep1),
              TourStep(targetId: TourIds.productName, text: s.tourProductStep2),
              TourStep(
                targetId: TourIds.productSalePrice,
                text: s.tourProductStep3,
              ),
              TourStep(
                  targetId: TourIds.productStock, text: s.tourProductStep4,),
              TourStep(
                targetId: TourIds.productBuyPrice,
                text: s.tourProductStep5,
              ),
              TourStep(targetId: TourIds.productSave, text: s.tourProductStep6),
            ],
          ),
        TrainingTour.sell => TourDefinition(
            id: 'sell',
            icon: HkIcons.sell,
            title: s.tourSellTitle,
            description: s.tourSellDesc,
            startLabel: s.tourSellStart,
            steps: [
              TourStep(
                targetId: TourIds.sellFirstProduct,
                text: s.tourSellStep1,
              ),
              TourStep(targetId: TourIds.sellCartBar, text: s.tourSellStep2),
              TourStep(targetId: TourIds.sellQuantity, text: s.tourSellStep3),
              TourStep(targetId: TourIds.sellContinue, text: s.tourSellStep4),
              TourStep(targetId: TourIds.sellCash, text: s.tourSellStep5),
              TourStep(targetId: TourIds.sellConfirm, text: s.tourSellStep6),
            ],
          ),
        TrainingTour.due => TourDefinition(
            id: 'due',
            icon: HkIcons.dueLedger,
            title: s.tourDueTitle,
            description: s.tourDueDesc,
            startLabel: s.tourDueStart,
            steps: [
              TourStep(
                targetId: TourIds.dueSummary,
                text: s.tourDueStep1,
                passThrough: false,
              ),
              TourStep(
                targetId: TourIds.dueSampleCustomer,
                text: s.tourDueStep2,
              ),
              TourStep(targetId: TourIds.dueGive, text: s.tourDueStep3),
              TourStep(targetId: TourIds.dueAmount, text: s.tourDueStep4),
              TourStep(targetId: TourIds.dueSave, text: s.tourDueStep5),
            ],
          ),
        TrainingTour.report => TourDefinition(
            id: 'report',
            icon: HkIcons.businessReport,
            title: s.tourReportTitle,
            description: s.tourReportDesc,
            startLabel: s.tourReportStart,
            practice: false,
            steps: [
              TourStep(
                targetId: TourIds.reportIncomeExpense,
                text: s.tourReportStep1,
                passThrough: false,
              ),
              TourStep(
                targetId: TourIds.reportSales,
                text: s.tourReportStep2,
                passThrough: false,
              ),
              TourStep(
                targetId: TourIds.reportProfit,
                text: s.tourReportStep3,
                passThrough: false,
              ),
            ],
          ),
      };

  /// The real screen the tour runs on.
  Widget screen() => switch (this) {
        TrainingTour.addProduct => const ProductListScreen(),
        TrainingTour.sell => Builder(
            builder: (routeContext) => PermissionGate(
              permission: AppPermission.sell,
              child: SalesScreen(
                onBackPressed: () => Navigator.of(routeContext).maybePop(),
                salesSessionToken: 0,
              ),
            ),
          ),
        TrainingTour.due => const CustomersPage(),
        TrainingTour.report => const ReportsPage(),
      };
}

/// Opens [tour]'s real screen, shows its intro dialog and runs it. When it
/// ends (or the user cancels) the app comes back to [context]'s route.
Future<void> startTrainingTour(
  BuildContext context,
  TrainingTour tour, {
  TourController? controller,
}) async {
  final c = controller ?? TourController.instance;
  final navigator = Navigator.of(context);
  final returnRoute = ModalRoute.of(context);
  final definition = tour.definition(AppStrings.maybeOf(context));

  unawaitedPush(navigator, tour.screen());
  // Let the screen slide in before the intro shows over it.
  await Future<void>.delayed(const Duration(milliseconds: 400));
  if (!navigator.mounted) return;

  final start = await showTourIntro(navigator.context, definition);
  if (!navigator.mounted) return;
  if (!start) {
    navigator.popUntil((r) => r == returnRoute || r.isFirst);
    return;
  }
  c
    ..confirmExit = (() => showTourExitConfirm(navigator.context))
    ..showPracticeResult = ((message, details) => showPracticeResultSheet(
          navigator.context,
          message,
          details: details,
        ))
    ..start(definition, navigator: navigator, returnRoute: returnRoute);
}

/// Pushes [screen] without waiting for it to close.
void unawaitedPush(NavigatorState navigator, Widget screen) {
  navigator.push(MaterialPageRoute<void>(builder: (_) => screen));
}
