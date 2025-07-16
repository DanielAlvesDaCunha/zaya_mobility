// Produto: Interface que define o método de pagamento.
abstract class Payment {
  void processPayment();
}

// Produto concreto: Pagamento via Revolut.
class RevolutPayment implements Payment {
  @override
  void processPayment() {
    print("Processando pagamento via Revolut.");
    // Aqui você pode implementar toda a lógica de redirecionamento
    // e processamento do pagamento via Revolut.
  }
}

// Criador abstrato: Checkout.
abstract class Checkout {
  // Factory Method: os criadores concretos implementarão esse método.
  Payment createPayment();

  // Lógica principal de checkout que utiliza o produto.
  void doCheckout() {
    Payment payment = createPayment();
    payment.processPayment();
  }
}

// Criador concreto: Checkout para Revolut.
class RevolutCheckout extends Checkout {
  @override
  Payment createPayment() {
    return RevolutPayment();
  }
}
