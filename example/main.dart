import 'package:flutter/material.dart';
import 'package:jawupay_flutter_sdk/jawupay_flutter_sdk.dart';

void main() {
  runApp(const JawuPayExampleApp());
}

class JawuPayExampleApp extends StatelessWidget {
  const JawuPayExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    final sdk = JawuPay.initialize(
      const JawuPayConfig(
        publicKey: 'jawu_test_xxx',
        environment: JawuPayEnvironment.sandbox,
      ),
    );

    return MaterialApp(
      home: Scaffold(
        appBar: AppBar(title: const Text('JawuPay Example')),
        body: Center(
          child: JawuPayButton(
            sdk: sdk,
            params: const JawuPayCreatePaymentParams(
              amount: 1000,
              currency: 'XOF',
              country: 'BJ',
              paymentMethod: 'MOMO',
              customer: JawuPayCustomer(
                email: 'client@mail.com',
                phone: '+22900000000',
              ),
            ),
            onPending: (payment) => debugPrint('Pending ${payment.id}'),
            onSuccess: (payment) => debugPrint('Success ${payment.id}'),
            onFailure: (error) => debugPrint(error.message),
            child: const Text('Pay with JawuPay'),
          ),
        ),
      ),
    );
  }
}
