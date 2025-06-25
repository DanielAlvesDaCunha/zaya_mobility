class ReviewTravel {
  final int? travelId;    // agora opcional
  final double rating;
  final String comment;

  ReviewTravel({
    required this.travelId,
    required this.rating,
    required this.comment,
  });

  factory ReviewTravel.fromJson(Map<String, dynamic> json) {
    return ReviewTravel(
      travelId: json['travel_id'] != null
          ? (json['travel_id'] as num).toInt()
          : null,
      rating: (json['rating'] as num).toDouble(),
      comment: json['comment'] as String,
    );
  }
}
