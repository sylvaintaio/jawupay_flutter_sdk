library jawupay_flutter_sdk;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

enum JawuPayEnvironment { sandbox, production }

class JawuPayConfig {
  final String publicKey;
  final JawuPayEnvironment environment;
  final String? baseUrl;
  final String? merchantName;
  final String? callbackScheme;

  const JawuPayConfig({
    required this.publicKey,
    required this.environment,
    this.baseUrl,
    this.merchantName,
    this.callbackScheme,
  });

  String get resolvedBaseUrl {
    if (baseUrl != null && baseUrl!.isNotEmpty) {
      return baseUrl!;
    }
    return environment == JawuPayEnvironment.production
        ? 'https://api.jawupay.com'
        : 'https://sandbox-api.jawupay.com';
  }
}

class JawuPayCustomer {
  final String? email;
  final String? phone;
  final String? firstName;
  final String? lastName;

  const JawuPayCustomer({
    this.email,
    this.phone,
    this.firstName,
    this.lastName,
  });

  Map<String, dynamic> toJson() => {
        'email': email,
        'phone': phone,
        'firstName': firstName,
        'lastName': lastName,
      }..removeWhere((key, value) => value == null);
}

class JawuPayCreatePaymentParams {
  final int amount;
  final String currency;
  final String country;
  final String paymentMethod;
  final String? reference;
  final Map<String, String>? metadata;
  final JawuPayCustomer customer;

  const JawuPayCreatePaymentParams({
    required this.amount,
    required this.currency,
    required this.country,
    required this.paymentMethod,
    required this.customer,
    this.reference,
    this.metadata,
  });

  Map<String, dynamic> toJson() => {
        'amount': amount,
        'currency': currency,
        'country': country,
        'paymentMethod': paymentMethod,
        'reference': reference,
        'metadata': metadata,
        'customer': customer.toJson(),
      }..removeWhere((key, value) => value == null);
}

class JawuPayError implements Exception {
  final String code;
  final String message;
  final Map<String, dynamic> details;

  const JawuPayError({
    required this.code,
    required this.message,
    this.details = const {},
  });

  factory JawuPayError.fromJson(Map<String, dynamic> json) {
    return JawuPayError(
      code: json['code'] as String? ?? 'SDK_ERROR',
      message: json['message'] as String? ?? 'An unexpected error occurred',
      details: (json['details'] as Map?)?.cast<String, dynamic>() ?? const {},
    );
  }
}

class JawuPayPaymentSession {
  final String id;
  final String status;
  final String? checkoutUrl;
  final String? deepLinkUrl;
  final String? redirectUrl;
  final String? providerReference;
  final Map<String, dynamic> raw;

  const JawuPayPaymentSession({
    required this.id,
    required this.status,
    this.checkoutUrl,
    this.deepLinkUrl,
    this.redirectUrl,
    this.providerReference,
    this.raw = const {},
  });

  factory JawuPayPaymentSession.fromJson(Map<String, dynamic> json) {
    return JawuPayPaymentSession(
      id: json['id'] as String,
      status: json['status'] as String? ?? 'pending',
      checkoutUrl: json['checkoutUrl'] as String?,
      deepLinkUrl: json['deepLinkUrl'] as String?,
      redirectUrl: json['redirectUrl'] as String?,
      providerReference: json['providerReference'] as String?,
      raw: json,
    );
  }
}

typedef JawuPaySuccessCallback = void Function(JawuPayPaymentSession payment);
typedef JawuPayPendingCallback = void Function(JawuPayPaymentSession payment);
typedef JawuPayFailureCallback = void Function(JawuPayError error);

class JawuPay {
  final JawuPayConfig _config;

  JawuPay._(this._config);

  static JawuPay initialize(JawuPayConfig config) {
    return JawuPay._(config);
  }

  Future<JawuPayPaymentSession> createPayment(
    JawuPayCreatePaymentParams params,
  ) async {
    final response = await http.post(
      Uri.parse('${_config.resolvedBaseUrl}/v1/payments'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer ${_config.publicKey}',
      },
      body: jsonEncode(params.toJson()),
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _parseError(response);
    }

    return JawuPayPaymentSession.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<JawuPayPaymentSession> verifyPayment(String paymentId) async {
    final response = await http.get(
      Uri.parse('${_config.resolvedBaseUrl}/v1/payments/$paymentId'),
      headers: {
        'Authorization': 'Bearer ${_config.publicKey}',
      },
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _parseError(response);
    }

    return JawuPayPaymentSession.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<void> openCheckout(
    BuildContext context,
    JawuPayPaymentSession session, {
    JawuPaySuccessCallback? onSuccess,
    JawuPayPendingCallback? onPending,
    JawuPayFailureCallback? onFailure,
  }) async {
    final target = session.deepLinkUrl ?? session.checkoutUrl ?? session.redirectUrl;
    if (target == null || target.isEmpty) {
      onFailure?.call(
        const JawuPayError(
          code: 'CHECKOUT_NOT_AVAILABLE',
          message: 'No checkout URL was returned by JawuPay.',
        ),
      );
      return;
    }

    onPending?.call(session);
    final launched = await launchUrl(
      Uri.parse(target),
      mode: LaunchMode.externalApplication,
    );

    if (!launched) {
      onFailure?.call(
        JawuPayError(
          code: 'CHECKOUT_LAUNCH_FAILED',
          message: 'Unable to open the payment flow.',
          details: {'target': target},
        ),
      );
      return;
    }

    final verified = await verifyPayment(session.id);
    if (verified.status == 'success') {
      onSuccess?.call(verified);
      return;
    }
    if (verified.status == 'failed') {
      onFailure?.call(
        JawuPayError(
          code: 'PAYMENT_FAILED',
          message: 'Transaction failed',
          details: verified.raw,
        ),
      );
      return;
    }
    onPending?.call(verified);
  }

  JawuPayError _parseError(http.Response response) {
    try {
      return JawuPayError.fromJson(
        jsonDecode(response.body) as Map<String, dynamic>,
      );
    } catch (_) {
      return JawuPayError(
        code: 'SDK_HTTP_ERROR',
        message: 'JawuPay request failed with status ${response.statusCode}',
        details: {'status': response.statusCode},
      );
    }
  }
}

class JawuPayButton extends StatelessWidget {
  final JawuPay sdk;
  final JawuPayCreatePaymentParams params;
  final Future<void> Function(JawuPayPaymentSession session)? onCreated;
  final JawuPaySuccessCallback? onSuccess;
  final JawuPayPendingCallback? onPending;
  final JawuPayFailureCallback? onFailure;
  final Widget child;

  const JawuPayButton({
    super.key,
    required this.sdk,
    required this.params,
    required this.child,
    this.onCreated,
    this.onSuccess,
    this.onPending,
    this.onFailure,
  });

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: () async {
        try {
          final session = await sdk.createPayment(params);
          await onCreated?.call(session);
          await sdk.openCheckout(
            context,
            session,
            onSuccess: onSuccess,
            onPending: onPending,
            onFailure: onFailure,
          );
        } on JawuPayError catch (error) {
          onFailure?.call(error);
        }
      },
      child: child,
    );
  }
}
