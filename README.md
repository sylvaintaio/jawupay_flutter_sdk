# JawuPay Flutter SDK

## Scope

This SDK is intended for Flutter apps integrating JawuPay through a merchant backend adapter.

The current `jawupay-orchestrator` payment API requires partner-secret request signing, so mobile clients should not call it directly.

Recommended flow:

- Flutter app -> merchant backend adapter -> `jawupay-orchestrator`

## Quick Start

```dart
final sdk = JawuPay.initialize(
  const JawuPayConfig(
    publicKey: 'jawu_test_xxx',
    environment: JawuPayEnvironment.sandbox,
    baseUrl: 'https://merchant.example.com',
  ),
);

final session = await sdk.createPayment(
  const JawuPayCreatePaymentParams(
    amount: 1000,
    currency: 'XOF',
    country: 'BJ',
    paymentMethod: 'MOMO',
    customer: JawuPayCustomer(
      email: 'client@mail.com',
      phone: '+22900000000',
    ),
  ),
);

await sdk.openCheckout(
  context,
  session,
  onPending: (payment) => debugPrint(payment.id),
  onFailure: (error) => debugPrint(error.message),
);
```
