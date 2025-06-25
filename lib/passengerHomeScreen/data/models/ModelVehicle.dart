class Vehicle {
  final int id;
  final String brand;
  final String model;
  final String licensePlate;
  final int year;
  final String color;

  Vehicle({
    required this.id,
    required this.brand,
    required this.model,
    required this.licensePlate,
    required this.year,
    required this.color,
  });

  factory Vehicle.fromJson(Map<String, dynamic> json) {
    return Vehicle(
      id: json['id'] ?? 0, // Se for null, usa 0 como valor padrão
      brand: json['brand'] ?? "Desconhecido",
      model: json['model'] ?? "Desconhecido",
      licensePlate: json['license_plate'] ?? "Sem placa",
      year: json['year'] ?? 0, // Se for null, usa 0
      color: json['color'] ?? "Indefinido",
    );
  }
}
