import 'package:syt/feature/paymentStripe/models/payment_method.dart';
import 'package:syt/feature/paymentStripe/presentation/wallet_screen.dart';

abstract class StripeRepository {
  Future<List<PaymentMethod>> getSavedPaymentMethods();
  Future<Map<String, dynamic>> createPaymentSheetParams({required int amount, required String currency});
  Future<Map<String, dynamic>> createSetupIntentParams({required String currency});
}