/// Entity Model Class
/// Represents a geographic entity with location and details
class Entity {
  // Properties of an entity
  final int? id; // Unique identifier (from server)
  final String title; // Name/title of the entity
  final double lat; // Latitude coordinate
  final double lon; // Longitude coordinate
  final String? image; // Image filename (optional)

  /// Constructor - Creates a new Entity object
  Entity({
    this.id,
    required this.title,
    required this.lat,
    required this.lon,
    this.image,
  });

  /// Factory method - Creates Entity from JSON data (from server)
  factory Entity.fromJson(Map<String, dynamic> json) {
    try {
      return Entity(
        // Safely parse ID (could be string or int)
        id: json['id'] is String ? int.tryParse(json['id']) : json['id'],
        // Safely get title with default empty string
        title: json['title']?.toString() ?? '',
        // Safely parse coordinates with default values
        lat: double.tryParse(json['lat']?.toString() ?? '0') ?? 0.0,
        lon: double.tryParse(json['lon']?.toString() ?? '0') ?? 0.0,
        // Safely get image filename
        image: json['image']?.toString(),
      );
    } catch (e) {
      print('❌ Error parsing Entity from JSON: $e');
      // Return a safe default entity if parsing fails
      return Entity(title: 'Error Entity', lat: 0.0, lon: 0.0);
    }
  }

  /// Convert Entity to JSON for sending to server
  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'title': title,
      'lat': lat,
      'lon': lon,
      if (image != null) 'image': image,
    };
  }

  /// Get full URL for image (if exists)
  String get fullImageUrl {
    if (image == null || image!.isEmpty) return '';
    if (image!.startsWith('http')) return image!;
    return 'https://labs.anontech.info/cse489/t3/$image';
  }

  /// Check if entity has an image
  bool get hasImage => image != null && image!.isNotEmpty;
}
