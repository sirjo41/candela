import 'package:candela_app/features/merchant/models/merchant_offer_form.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('uses server fees when the merchant fee has not loaded yet', () {
    final payload = MerchantOfferForm().toApiPayload();

    expect(payload, isNot(contains('creation_fee')));
    expect(payload, isNot(contains('redemption_fee')));
  });

  test('includes merchant fees after they are loaded', () {
    final form = MerchantOfferForm()
      ..creationFee = 12
      ..redemptionFee = 3;

    final payload = form.toApiPayload();

    expect(payload['creation_fee'], 12);
    expect(payload['redemption_fee'], 3);
  });
}
