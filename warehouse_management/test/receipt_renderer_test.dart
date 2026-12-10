import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wavezly/services/receipt_renderer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  ReceiptRenderer.useGoogleFonts = false;

  const shop = ReceiptShopInfo(
      name: 'মেসার্স করিম স্টোর',
      address: 'চকবাজার, ঢাকা',
      phone: '01711000000');

  for (final mm in [58, 80]) {
    testWidgets('renders a ${mm}mm receipt at printer width', (tester) async {
      await tester.runAsync(() async {
        final layout = ReceiptLayout(
            paperMm: mm, showLogo: false, showQr: true, footer: 'ধন্যবাদ!');
        final image =
            await ReceiptRenderer.render(ReceiptData.sample(shop), layout);
        expect(image.width, mm == 80 ? 576 : 384);
        expect(image.height, greaterThan(200));

        final raster = await ReceiptRenderer.toRasterImage(image);
        expect(raster.width, image.width);
        expect(raster.height, image.height);

        final out = Platform.environment['RECEIPT_PNG_OUT'];
        if (out != null) {
          await File('$out/receipt_$mm.png')
              .writeAsBytes(await ReceiptRenderer.toPng(image));
        }
      });
    });
  }

  testWidgets('prints wallet payment QRs after the totals', (tester) async {
    await tester.runAsync(() async {
      const layout = ReceiptLayout(
          paperMm: 58, showLogo: false, showQr: false, footer: '');
      final plain =
          await ReceiptRenderer.render(ReceiptData.sample(shop), layout);
      final withQr = await ReceiptRenderer.render(
        ReceiptData.sample(shop, paymentQrs: const [
          ReceiptPaymentQr(
              providerLabel: 'বিকাশ',
              accountNumber: '01711234567',
              accountName: 'রহমান স্টোর'),
        ]),
        layout,
      );
      expect(withQr.width, plain.width);
      expect(withQr.height, greaterThan(plain.height + 150));

      final two = await ReceiptRenderer.render(
        ReceiptData.sample(shop, paymentQrs: const [
          ReceiptPaymentQr(providerLabel: 'বিকাশ', accountNumber: '01711234567'),
          ReceiptPaymentQr(providerLabel: 'নগদ', accountNumber: '01811234567'),
        ]),
        layout,
      );
      expect(two.height, greaterThan(withQr.height));
    });
  });
}
