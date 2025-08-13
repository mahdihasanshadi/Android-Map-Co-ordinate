class Entity {
  final int id;
  final String title;
  final double lat;
  final double lon;
  final String image;

  Entity({
    required this.id,
    required this.title,
    required this.lat,
    required this.lon,
    required this.image,
  });

  static const String imageBaseUrl = 'https://labs.anontech.info/cse489/t3/';

  // No default image URL needed - we'll use local map icons in the UI
  static const String defaultImageUrl = '';

  String get fullImageUrl {
    if (image.isEmpty || image == 'null' || image == 'images/') {
      return ''; // Return empty string to trigger placeholder map icon
    }
    return image.startsWith('http') ? image : imageBaseUrl + image;
  }

  // Check if the entity has a valid image
  bool get hasValidImage =>
      image.isNotEmpty && image != 'null' && image != 'images/';

  // Get a safe image URL that won't cause decoding errors
  String get safeImageUrl {
    if (!hasValidImage) {
      return ''; // Return empty string to trigger placeholder map icon
    }
    return fullImageUrl;
  }

  factory Entity.fromJson(Map<String, dynamic> json) {
    // Handle empty strings and invalid coordinates
    double parseCoordinate(dynamic value) {
      if (value == null || value.toString().trim().isEmpty) {
        return 0.0; // Default to 0.0 for empty/invalid coordinates
      }
      try {
        return double.parse(value.toString());
      } catch (e) {
        return 0.0; // Default to 0.0 if parsing fails
      }
    }

    // Handle image field with better null/empty checking
    String parseImage(dynamic value) {
      if (value == null) return '';
      final imageStr = value.toString().trim();
      if (imageStr.isEmpty || imageStr == 'null' || imageStr == 'images/') {
        return '';
      }
      return imageStr;
    }

    return Entity(
      id: int.parse(json['id'].toString()),
      title: json['title'] ?? '',
      lat: parseCoordinate(json['lat']),
      lon: parseCoordinate(json['lon']),
      image: parseImage(json['image']),
    );
  }

  Map<String, dynamic> toJson() {
    return {'id': id, 'title': title, 'lat': lat, 'lon': lon, 'image': image};
  }
}
