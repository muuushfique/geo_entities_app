import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../models/entity.dart';

/// API Service Class
/// Handles all communication with the server
/// CRUD Operations: Create, Read, Update, Delete
class ApiService {
  // Server endpoint URL
  static const String baseUrl = 'https://labs.anontech.info/cse489/t3/api.php';
  static const Duration timeoutDuration = Duration(seconds: 15);

  /// READ - Get all entities from server
  Future<List<Entity>> getEntities() async {
    try {
      print('🌐 Fetching entities from server...');

      final response =
          await http.get(Uri.parse(baseUrl)).timeout(timeoutDuration);

      print('📡 Server response: ${response.statusCode}');

      // Check if request was successful
      if (response.statusCode == 200) {
        final dynamic data = json.decode(response.body);

        // Ensure data is a list
        if (data is List) {
          final entities = data
              .map((item) => Entity.fromJson(item))
              .where((entity) =>
                  entity.title.isNotEmpty) // Filter out invalid entities
              .toList();

          print('✅ Successfully loaded ${entities.length} entities');
          return entities;
        } else {
          print('❌ Server returned invalid data format');
          return [];
        }
      } else {
        print('❌ Server error: ${response.statusCode}');
        return [];
      }
    } catch (e) {
      print('❌ Network error while fetching entities: $e');
      return []; // Return empty list instead of crashing
    }
  }

  /// CREATE - Add new entity to server
  Future<bool> createEntity({
    required String title,
    required double lat,
    required double lon,
    File? image,
  }) async {
    try {
      print('📤 Creating new entity: $title at ($lat, $lon)');

      var request = http.MultipartRequest('POST', Uri.parse(baseUrl));

      // Add form fields
      request.fields['title'] = title;
      request.fields['lat'] = lat.toString();
      request.fields['lon'] = lon.toString();

      // Add image if provided
      if (image != null) {
        print('📸 Adding image to request');
        var imageFile = await http.MultipartFile.fromPath('image', image.path);
        request.files.add(imageFile);
      }

      final response = await request.send().timeout(timeoutDuration);

      print('📡 Create response: ${response.statusCode}');
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      print('❌ Error creating entity: $e');
      return false;
    }
  }

  /// UPDATE - Modify existing entity on server
  Future<bool> updateEntity({
    required int id,
    required String title,
    required double lat,
    required double lon,
    File? image,
  }) async {
    try {
      print('📝 Updating entity ID: $id');

      var request = http.MultipartRequest('POST', Uri.parse(baseUrl));

      // Add form fields
      request.fields['id'] = id.toString();
      request.fields['title'] = title;
      request.fields['lat'] = lat.toString();
      request.fields['lon'] = lon.toString();
      request.fields['_method'] = 'PUT'; // Tell server this is an update

      // Add image if provided
      if (image != null) {
        print('📸 Updating image');
        var imageFile = await http.MultipartFile.fromPath('image', image.path);
        request.files.add(imageFile);
      }

      final response = await request.send().timeout(timeoutDuration);

      print('📡 Update response: ${response.statusCode}');
      return response.statusCode == 200;
    } catch (e) {
      print('❌ Error updating entity: $e');
      return false;
    }
  }

  /// DELETE - Remove entity from server
  Future<bool> deleteEntity(int id) async {
    try {
      print('🗑️ Deleting entity ID: $id');

      final response = await http.post(
        Uri.parse(baseUrl),
        body: {
          'id': id.toString(),
          '_method': 'DELETE', // Tell server this is a delete
        },
      ).timeout(timeoutDuration);

      print('📡 Delete response: ${response.statusCode}');
      return response.statusCode == 200;
    } catch (e) {
      print('❌ Error deleting entity: $e');
      return false;
    }
  }
}
