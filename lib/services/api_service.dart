import 'dart:convert';
import 'dart:io';
import 'dart:developer' as developer;
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import '../models/entity.dart';
import 'database_helper.dart';
import 'connectivity_service.dart';

class ApiService {
  static const String baseUrl = 'https://labs.anontech.info/cse489/t3/api.php';
  final DatabaseHelper _dbHelper = DatabaseHelper();
  final ConnectivityService _connectivityService = ConnectivityService();

  // Initialize connectivity monitoring
  Future<void> initialize() async {
    await _connectivityService.initialize();
  }

  Future<List<Entity>> fetchEntities() async {
    developer.log('Fetching entities', name: 'ApiService');

    // Check connectivity first
    final isConnected = await _connectivityService.checkConnectivity();
    developer.log('Internet connection: $isConnected', name: 'ApiService');

    if (!isConnected) {
      developer.log('No internet - returning cached data', name: 'ApiService');
      return await _getCachedEntities();
    }

    try {
      // Try to fetch from API
      final response = await http.get(Uri.parse(baseUrl));

      if (response.statusCode == 200) {
        final List data = json.decode(response.body);
        developer.log(
          'API returned ${data.length} entities',
          name: 'ApiService',
        );

        // Filter valid entities
        final validData = data.where((e) {
          final image = e['image'];
          return image != null &&
              image.toString().isNotEmpty &&
              image.toString() != 'null' &&
              image.toString() != 'images/';
        }).toList();

        final entities = validData.map((e) => Entity.fromJson(e)).toList();

        // Cache the new data
        await _dbHelper.insertEntities(entities);
        developer.log('Cached ${entities.length} entities', name: 'ApiService');

        return entities;
      } else {
        developer.log('API failed, using cache', name: 'ApiService');
        return await _getCachedEntities();
      }
    } catch (e) {
      developer.log('API error, using cache: $e', name: 'ApiService');
      return await _getCachedEntities();
    }
  }

  Future<List<Entity>> _getCachedEntities() async {
    try {
      final entities = await _dbHelper.getEntities();
      developer.log(
        'Retrieved ${entities.length} cached entities',
        name: 'ApiService',
      );
      return entities;
    } catch (e) {
      developer.log('Cache error: $e', name: 'ApiService');
      return [];
    }
  }

  Future<Entity> createEntity({
    required String title,
    required double lat,
    required double lon,
    required File imageFile,
  }) async {
    developer.log(
      'Creating entity: title="$title", lat=$lat, lon=$lon',
      name: 'ApiService',
    );

    // Validate input
    _validateEntityData(title, lat, lon);

    // Process image
    final processedImage = await _processImage(imageFile);

    // Check connectivity
    final isConnected = await _connectivityService.checkConnectivity();

    if (isConnected) {
      // Try to create online
      try {
        final entity = await _createEntityOnline(
          title,
          lat,
          lon,
          processedImage,
        );
        // Cache the created entity
        await _dbHelper.insertOrUpdateEntity(entity);
        return entity;
      } catch (e) {
        developer.log(
          'Online creation failed, creating offline: $e',
          name: 'ApiService',
        );
        // Fall back to offline creation
        return await _createEntityOffline(title, lat, lon, processedImage);
      }
    } else {
      // Create offline
      return await _createEntityOffline(title, lat, lon, processedImage);
    }
  }

  // Helper methods for offline support
  void _validateEntityData(String title, double lat, double lon) {
    if (title.trim().isEmpty) {
      throw ArgumentError('Title cannot be empty');
    }
    if (title.length > 255) {
      throw ArgumentError('Title too long (max 255 characters)');
    }
    if (lat < -90 || lat > 90) {
      throw ArgumentError('Invalid latitude');
    }
    if (lon < -180 || lon > 180) {
      throw ArgumentError('Invalid longitude');
    }
  }

  Future<List<int>> _processImage(File imageFile) async {
    developer.log(
      'Processing image file: ${imageFile.path}',
      name: 'ApiService',
    );

    // Check file extension and validate image format
    final fileExtension = imageFile.path.split('.').last.toLowerCase();
    developer.log('Image file extension: $fileExtension', name: 'ApiService');

    // List of supported image formats
    final supportedFormats = ['jpg', 'jpeg', 'png', 'gif', 'bmp', 'webp'];
    if (!supportedFormats.contains(fileExtension)) {
      developer.log(
        'Unsupported image format: $fileExtension',
        name: 'ApiService',
      );
      throw ArgumentError(
        'Unsupported image format: $fileExtension. Supported: ${supportedFormats.join(', ')}',
      );
    }

    // Resize image to 800x600
    final bytes = await imageFile.readAsBytes();
    developer.log('Image file size: ${bytes.length} bytes', name: 'ApiService');

    final originalImage = img.decodeImage(bytes);
    if (originalImage == null) {
      developer.log('Failed to decode image file', name: 'ApiService');
      throw ArgumentError('Invalid image file - could not decode image');
    }

    developer.log(
      'Original image dimensions: ${originalImage.width}x${originalImage.height}',
      name: 'ApiService',
    );

    final resizedImage = img.copyResize(originalImage, width: 800, height: 600);
    final resizedBytes = img.encodeJpg(resizedImage);
    developer.log(
      'Resized image size: ${resizedBytes.length} bytes',
      name: 'ApiService',
    );

    return resizedBytes;
  }

  Future<Entity> _createEntityOnline(
    String title,
    double lat,
    double lon,
    List<int> imageBytes,
  ) async {
    developer.log('Creating entity online', name: 'ApiService');

    final request = http.MultipartRequest('POST', Uri.parse(baseUrl));
    request.fields['title'] = title.trim();
    request.fields['lat'] = lat.toString();
    request.fields['lon'] = lon.toString();
    request.files.add(
      http.MultipartFile.fromBytes('image', imageBytes, filename: 'image.jpg'),
    );

    final response = await request.send();
    final responseBody = await response.stream.bytesToString();

    if (response.statusCode == 200 || response.statusCode == 201) {
      final data = json.decode(responseBody);
      developer.log(
        'Successfully created entity with ID: ${data['id']}',
        name: 'ApiService',
      );
      return Entity.fromJson(data);
    } else {
      throw Exception(
        'Creation failed: ${response.statusCode} - $responseBody',
      );
    }
  }

  Future<Entity> _createEntityOffline(
    String title,
    double lat,
    double lon,
    List<int> imageBytes,
  ) async {
    developer.log('Creating entity offline', name: 'ApiService');

    // Generate temporary negative ID for offline entities
    final tempId = -DateTime.now().millisecondsSinceEpoch;

    // Save image locally (you'll need to implement local image storage)
    final imagePath = await _saveImageLocally(imageBytes, tempId);

    final entity = Entity(
      id: tempId,
      title: title,
      lat: lat,
      lon: lon,
      image: imagePath,
    );

    // Cache with offline flag
    await _dbHelper.insertOrUpdateEntity(entity, isOffline: true);
    developer.log(
      'Created offline entity with ID: $tempId',
      name: 'ApiService',
    );

    return entity;
  }

  Future<String> _saveImageLocally(List<int> imageBytes, int entityId) async {
    // Implement local image storage
    // For now, return a placeholder path
    return 'local://entity_$entityId.jpg';
  }

  // Add method to force refresh from API
  Future<List<Entity>> refreshEntities() async {
    developer.log('Forcing refresh from API', name: 'ApiService');
    await _dbHelper.clearEntities(); // Clear cache
    return fetchEntities(); // This will fetch fresh data
  }

  // Add method to get nearby entities
  Future<List<Entity>> getNearbyEntities(
    double lat,
    double lon,
    double radiusKm,
  ) async {
    developer.log(
      'Getting entities within ${radiusKm}km of ($lat, $lon)',
      name: 'ApiService',
    );
    return await _dbHelper.getEntitiesNearby(lat, lon, radiusKm);
  }

  // Sync offline entities when connection is restored
  Future<void> syncOfflineEntities() async {
    final isConnected = await _connectivityService.checkConnectivity();
    if (!isConnected) {
      developer.log('No internet connection for sync', name: 'ApiService');
      return;
    }

    final offlineEntities = await _dbHelper.getEntitiesNeedingSync();
    developer.log(
      'Syncing ${offlineEntities.length} offline entities',
      name: 'ApiService',
    );

    for (final entity in offlineEntities) {
      try {
        // Re-create entity online
        final imageFile = await _getImageFile(entity.image);
        if (imageFile != null) {
          await _createEntityOnline(
            entity.title,
            entity.lat,
            entity.lon,
            await imageFile.readAsBytes(),
          );

          // Mark as synced
          await _dbHelper.markEntitySynced(entity.id);
          developer.log('Synced entity: ${entity.title}', name: 'ApiService');
        }
      } catch (e) {
        developer.log(
          'Failed to sync entity ${entity.title}: $e',
          name: 'ApiService',
        );
      }
    }
  }

  Future<File?> _getImageFile(String imagePath) async {
    // Implement getting image file from local storage
    // For now, return null
    return null;
  }

  Future<Entity> updateEntity({
    required int id,
    required String title,
    required double lat,
    required double lon,
    File? imageFile,
  }) async {
    developer.log(
      'Updating entity ID: $id, title: "$title", lat: $lat, lon: $lon',
      name: 'ApiService',
    );

    // Input validation
    if (id <= 0) {
      developer.log('Validation failed: Invalid ID $id', name: 'ApiService');
      throw ArgumentError('ID must be a positive integer');
    }

    if (title.trim().isEmpty) {
      developer.log('Validation failed: Title is empty', name: 'ApiService');
      throw ArgumentError('Title cannot be empty');
    }

    if (title.length > 255) {
      developer.log(
        'Validation failed: Title too long (${title.length} chars)',
        name: 'ApiService',
      );
      throw ArgumentError('Title is too long (max 255 characters)');
    }

    if (lat < -90 || lat > 90) {
      developer.log(
        'Validation failed: Invalid latitude $lat',
        name: 'ApiService',
      );
      throw ArgumentError('Latitude must be between -90 and 90 degrees');
    }

    if (lon < -180 || lon > 180) {
      developer.log(
        'Validation failed: Invalid longitude $lon',
        name: 'ApiService',
      );
      throw ArgumentError('Longitude must be between -180 and 180 degrees');
    }

    try {
      // For PUT requests, some servers expect the ID in the URL or as a query parameter
      // Let's try both approaches to ensure compatibility
      final uri = Uri.parse('$baseUrl?id=${id.toString()}');

      // Some servers don't handle PUT requests with multipart data well
      // Let's try PUT first, and if it fails, we can fall back to POST with custom header
      var request = http.MultipartRequest('PUT', uri);

      // Add custom header to indicate this is an update operation
      request.headers['X-HTTP-Method-Override'] = 'PUT';

      // Add ID in both URL and body for maximum compatibility
      request.fields['id'] = id.toString();
      request.fields['title'] = title.trim();
      request.fields['lat'] = lat.toString();
      request.fields['lon'] = lon.toString();

      if (imageFile != null) {
        developer.log(
          'Processing image file for update: ${imageFile.path}',
          name: 'ApiService',
        );
        try {
          final bytes = await imageFile.readAsBytes();
          developer.log(
            'Update image file size: ${bytes.length} bytes',
            name: 'ApiService',
          );

          // Check file extension and validate image format
          final fileExtension = imageFile.path.split('.').last.toLowerCase();
          developer.log(
            'Image file extension: $fileExtension',
            name: 'ApiService',
          );

          // List of supported image formats
          final supportedFormats = ['jpg', 'jpeg', 'png', 'gif', 'bmp', 'webp'];
          if (!supportedFormats.contains(fileExtension)) {
            developer.log(
              'Unsupported image format: $fileExtension',
              name: 'ApiService',
            );
            throw ArgumentError(
              'Unsupported image format: $fileExtension. Supported: ${supportedFormats.join(', ')}',
            );
          }

          final originalImage = img.decodeImage(bytes);

          if (originalImage == null) {
            developer.log(
              'Failed to decode update image file using image package',
              name: 'ApiService',
            );
            throw ArgumentError('Invalid image file - could not decode image');
          }

          developer.log(
            'Update image dimensions: ${originalImage.width}x${originalImage.height}',
            name: 'ApiService',
          );

          final resizedImage = img.copyResize(
            originalImage,
            width: 800,
            height: 600,
          );
          final resizedBytes = img.encodeJpg(resizedImage);
          developer.log(
            'Update resized image size: ${resizedBytes.length} bytes',
            name: 'ApiService',
          );

          request.files.add(
            http.MultipartFile.fromBytes(
              'image',
              resizedBytes,
              filename: 'image.jpg',
            ),
          );
        } catch (e) {
          developer.log(
            'Failed to process update image: $e',
            name: 'ApiService',
            error: e,
          );
          throw ArgumentError('Failed to process image: $e');
        }
      } else {
        developer.log('No image file provided for update', name: 'ApiService');
      }

      developer.log('Sending PUT request to update entity', name: 'ApiService');
      developer.log('Request fields: ${request.fields}', name: 'ApiService');
      developer.log(
        'Request files count: ${request.files.length}',
        name: 'ApiService',
      );
      developer.log('Request URL: ${request.url}', name: 'ApiService');
      developer.log('Request method: ${request.method}', name: 'ApiService');

      final response = await request.send();
      final responseBody = await response.stream.bytesToString();

      developer.log(
        'Update API response status: ${response.statusCode}',
        name: 'ApiService',
      );
      developer.log(
        'Update API response body: $responseBody',
        name: 'ApiService',
      );
      developer.log(
        'Response headers: ${response.headers}',
        name: 'ApiService',
      );

      // Handle different response status codes
      if (response.statusCode == 200 || response.statusCode == 201) {
        try {
          final data = json.decode(responseBody);
          developer.log(
            'Successfully updated entity with ID: ${data['id']}',
            name: 'ApiService',
          );
          return Entity.fromJson(data);
        } catch (e) {
          developer.log(
            'Failed to parse update JSON response: $e',
            name: 'ApiService',
            error: e,
          );
          throw Exception('Invalid JSON response from server: $e');
        }
      } else if (response.statusCode == 400) {
        developer.log(
          'Update bad request error: $responseBody',
          name: 'ApiService',
        );

        // If we get a "Missing entity ID" error, try with POST method as fallback
        if (responseBody.contains('Missing entity ID') ||
            responseBody.contains('missing entity id')) {
          developer.log(
            'Trying POST method as fallback for update',
            name: 'ApiService',
          );

          try {
            final postRequest = http.MultipartRequest('POST', uri);
            postRequest.headers['X-HTTP-Method-Override'] = 'PUT';
            postRequest.fields['id'] = id.toString();
            postRequest.fields['title'] = title.trim();
            postRequest.fields['lat'] = lat.toString();
            postRequest.fields['lon'] = lon.toString();

            if (imageFile != null) {
              // Re-add image file to POST request
              final bytes = await imageFile.readAsBytes();
              final originalImage = img.decodeImage(bytes);
              if (originalImage != null) {
                final resizedImage = img.copyResize(
                  originalImage,
                  width: 800,
                  height: 600,
                );
                final resizedBytes = img.encodeJpg(resizedImage);
                postRequest.files.add(
                  http.MultipartFile.fromBytes(
                    'image',
                    resizedBytes,
                    filename: 'image.jpg',
                  ),
                );
              }
            }

            final postResponse = await postRequest.send();
            final postResponseBody = await postResponse.stream.bytesToString();

            developer.log(
              'POST fallback response status: ${postResponse.statusCode}',
              name: 'ApiService',
            );
            developer.log(
              'POST fallback response body: $postResponseBody',
              name: 'ApiService',
            );

            if (postResponse.statusCode == 200 ||
                postResponse.statusCode == 201) {
              final data = json.decode(postResponseBody);
              developer.log(
                'Successfully updated entity with POST fallback, ID: ${data['id']}',
                name: 'ApiService',
              );
              return Entity.fromJson(data);
            } else {
              throw Exception(
                'POST fallback also failed: ${postResponse.statusCode} - $postResponseBody',
              );
            }
          } catch (fallbackError) {
            developer.log(
              'POST fallback failed: $fallbackError',
              name: 'ApiService',
              error: fallbackError,
            );
            throw Exception(
              'Update failed with both PUT and POST methods: $responseBody',
            );
          }
        }

        throw Exception('Bad request: Invalid data provided');
      } else if (response.statusCode == 404) {
        developer.log(
          'Entity not found for update: ID $id',
          name: 'ApiService',
        );
        throw Exception('Entity not found with ID: $id');
      } else if (response.statusCode == 500) {
        developer.log('Update server error: $responseBody', name: 'ApiService');
        throw Exception(
          'Server error: ${responseBody.isNotEmpty ? responseBody : 'Internal server error'}',
        );
      } else {
        developer.log(
          'Update unexpected status code: ${response.statusCode}',
          name: 'ApiService',
        );
        throw Exception(
          'Update failed with status code ${response.statusCode}: $responseBody',
        );
      }
    } on ArgumentError {
      rethrow; // Re-throw validation errors as-is
    } on FormatException catch (e) {
      throw Exception('Data format error: $e');
    } on http.ClientException catch (e) {
      throw Exception('Network error: $e');
    } catch (e) {
      throw Exception('Unexpected error during update: $e');
    }
  }

  Future<void> deleteEntity(int id) async {
    developer.log('Deleting entity with ID: $id', name: 'ApiService');

    if (id <= 0) {
      developer.log(
        'Validation failed: Invalid ID $id for deletion',
        name: 'ApiService',
      );
      throw ArgumentError('ID must be a positive integer');
    }

    try {
      developer.log(
        'Sending DELETE request for entity ID: $id',
        name: 'ApiService',
      );

      final response = await http.delete(
        Uri.parse(baseUrl),
        body: {'id': id.toString()},
      );

      developer.log(
        'Delete API response status: ${response.statusCode}',
        name: 'ApiService',
      );
      developer.log(
        'Delete API response body: ${response.body}',
        name: 'ApiService',
      );

      if (response.statusCode == 200) {
        developer.log(
          'Successfully deleted entity with ID: $id',
          name: 'ApiService',
        );
      } else if (response.statusCode == 404) {
        developer.log(
          'Entity not found for deletion: ID $id',
          name: 'ApiService',
        );
        throw Exception('Entity not found with ID: $id');
      } else if (response.statusCode == 500) {
        developer.log(
          'Server error during deletion: ${response.body}',
          name: 'ApiService',
        );
        throw Exception(
          'Server error: ${response.body.isNotEmpty ? response.body : 'Internal server error'}',
        );
      } else {
        developer.log(
          'Delete failed with status code: ${response.statusCode}',
          name: 'ApiService',
        );
        throw Exception('Failed to delete entity: HTTP ${response.statusCode}');
      }
    } catch (e) {
      developer.log(
        'Error deleting entity ID $id: $e',
        name: 'ApiService',
        error: e,
      );
      throw Exception('API error: $e');
    }
  }
}
