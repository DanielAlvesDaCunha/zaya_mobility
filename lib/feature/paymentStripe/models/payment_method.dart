class PaymentMethod {
  final String id;
  final String brand;
  final String last4;

  PaymentMethod({required this.id, required this.brand, required this.last4});

  factory PaymentMethod.fromJson(Map<String, dynamic> json) {
    return PaymentMethod(
      id: json['id'],
      brand: json['card']['brand'],
      last4: json['card']['last4'],
    );
  }
}