import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'dart:io';
import 'models/entity.dart';
import 'services/api_service.dart';

/// Main App Entry Point
void main() {
  runApp(const GeoEntitiesApp());
}

/// Root Application Widget
class GeoEntitiesApp extends StatelessWidget {
  const GeoEntitiesApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Geographic Entities App',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        useMaterial3: true,
      ),
      home: const MapScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}

/// Map Screen - Main screen showing Google Maps with entity markers
class MapScreen extends StatefulWidget {
  const MapScreen({Key? key}) : super(key: key);

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  // Controllers and Variables
  GoogleMapController? _mapController;
  static const LatLng _bangladeshCenter = LatLng(23.6850, 90.3563);
  final ApiService _apiService = ApiService();

  // Data Storage
  List<Entity> _entities = [];
  Set<Marker> _markers = {};
  bool _isLoading = false;
  LatLng? _tappedLocation; // NEW: Store tapped location

  @override
  void initState() {
    super.initState();
    _loadEntitiesFromServer();
  }

  /// Load entities from server and update map
  void _loadEntitiesFromServer() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final entities = await _apiService.getEntities();

      if (mounted) {
        setState(() {
          _entities = entities;
          _isLoading = false;
          _updateMapMarkers();
        });

        _showMessage('✅ Loaded ${entities.length} entities');
      }
    } catch (e) {
      print('❌ Error loading entities: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        _showMessage('❌ Failed to load entities');
      }
    }
  }

  /// NEW: Handle map tap to select location
  void _onMapTap(LatLng location) {
    setState(() {
      _tappedLocation = location;
      _updateMapMarkers();
    });
    _showMessage(
        '📌 Location selected: ${location.latitude.toStringAsFixed(4)}, ${location.longitude.toStringAsFixed(4)}');
  }

  /// Update markers on the map
  void _updateMapMarkers() {
    _markers.clear();

    // Add default Bangladesh center marker
    _markers.add(const Marker(
      markerId: MarkerId('bangladesh_center'),
      position: _bangladeshCenter,
      infoWindow: InfoWindow(
        title: '🇧🇩 Bangladesh Center',
        snippet: 'Default location',
      ),
    ));

    // Add markers for each entity
    for (var entity in _entities) {
      _markers.add(Marker(
        markerId: MarkerId('entity_${entity.id}'),
        position: LatLng(entity.lat, entity.lon),
        infoWindow: InfoWindow(
          title: '${entity.hasImage ? "📷 " : ""}${entity.title}',
          snippet:
              'Tap for details • Lat: ${entity.lat.toStringAsFixed(4)}, Lon: ${entity.lon.toStringAsFixed(4)}',
        ),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
        onTap: () => _showEntityDetails(entity),
      ));
    }

    // NEW: Add tapped location marker
    if (_tappedLocation != null) {
      _markers.add(Marker(
        markerId: const MarkerId('tapped_location'),
        position: _tappedLocation!,
        infoWindow: const InfoWindow(
          title: '📌 Selected Location',
          snippet: 'Tap the + button to add entity here',
        ),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange),
      ));
    }

    print('🗺️ Updated map with ${_markers.length} markers');
  }

  /// Show entity details in a dialog
  void _showEntityDetails(Entity entity) {
    showDialog(
      context: context,
      builder: (context) => EntityDetailDialog(
        entity: entity,
        onUpdate: () => _loadEntitiesFromServer(),
        onDelete: () => _loadEntitiesFromServer(),
      ),
    );
  }

  /// Show message to user
  void _showMessage(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Entities Map (${_entities.length})'),
        backgroundColor: Colors.blue[700],
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadEntitiesFromServer,
            tooltip: 'Refresh Entities',
          ),
        ],
      ),
      drawer: const AppDrawer(),
      body: Stack(
        children: [
          // Google Map with tap functionality
          GoogleMap(
            initialCameraPosition: const CameraPosition(
              target: _bangladeshCenter,
              zoom: 7.0,
            ),
            onMapCreated: (GoogleMapController controller) {
              _mapController = controller;
            },
            markers: _markers,
            onTap: _onMapTap, // NEW: Enable map tap
          ),

          // Loading overlay
          if (_isLoading)
            Container(
              color: Colors.black26,
              child: const Center(
                child: CircularProgressIndicator(),
              ),
            ),

          // Add Entity Button + Clear Selection Button (Fixed position - left bottom)
          Positioned(
            left: 16,
            bottom: 16,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Main Add Button
                FloatingActionButton(
                  heroTag: "add_entity",
                  onPressed: () async {
                    final result = await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => EntityFormScreen(
                          tappedLocation:
                              _tappedLocation, // Pass tapped location
                        ),
                      ),
                    );
                    if (result == true) {
                      setState(() {
                        _tappedLocation =
                            null; // Clear tapped location after adding
                      });
                      _loadEntitiesFromServer();
                    }
                  },
                  backgroundColor: Colors.blue[700],
                  child: const Icon(Icons.add, color: Colors.white),
                ),

                // Clear Selection Button (only show if location is tapped)
                if (_tappedLocation != null) ...[
                  const SizedBox(height: 8),
                  FloatingActionButton(
                    mini: true,
                    heroTag: "clear_selection",
                    onPressed: () {
                      setState(() {
                        _tappedLocation = null;
                        _updateMapMarkers();
                      });
                      _showMessage('📌 Selection cleared');
                    },
                    backgroundColor: Colors.red,
                    child:
                        const Icon(Icons.clear, color: Colors.white, size: 16),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Entity Form Screen - Create or Edit entities (WITH PHOTOS)
class EntityFormScreen extends StatefulWidget {
  final Entity? existingEntity;
  final LatLng? tappedLocation; // NEW: Receive tapped location

  const EntityFormScreen({
    Key? key,
    this.existingEntity,
    this.tappedLocation,
  }) : super(key: key);

  @override
  State<EntityFormScreen> createState() => _EntityFormScreenState();
}

class _EntityFormScreenState extends State<EntityFormScreen> {
  // Form Controllers
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _latController = TextEditingController();
  final TextEditingController _lonController = TextEditingController();

  // Services and State
  final ApiService _apiService = ApiService();
  final ImagePicker _imagePicker = ImagePicker();
  bool _isSubmitting = false;
  bool _isEditMode = false;
  File? _selectedImage; // NEW: Selected image file

  @override
  void initState() {
    super.initState();

    // Check if we're editing an existing entity
    if (widget.existingEntity != null) {
      _isEditMode = true;
      _titleController.text = widget.existingEntity!.title;
      _latController.text = widget.existingEntity!.lat.toString();
      _lonController.text = widget.existingEntity!.lon.toString();
    } else {
      // Use tapped location if available, otherwise default
      if (widget.tappedLocation != null) {
        _latController.text =
            widget.tappedLocation!.latitude.toStringAsFixed(6);
        _lonController.text =
            widget.tappedLocation!.longitude.toStringAsFixed(6);
      } else {
        _latController.text = '23.6850';
        _lonController.text = '90.3563';
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _latController.dispose();
    _lonController.dispose();
    super.dispose();
  }

  /// NEW: Show image picker options
  void _showImagePickerDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Select Image'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Take Photo'),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Choose from Gallery'),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  /// NEW: Pick image from camera or gallery
  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? image = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );

      if (image != null) {
        setState(() {
          _selectedImage = File(image.path);
        });
        _showMessage('📸 Image selected');
      }
    } catch (e) {
      _showMessage('❌ Failed to pick image: $e');
    }
  }

  /// Submit entity (create or update)
  void _submitEntity() async {
    // Validate input
    if (_titleController.text.trim().isEmpty) {
      _showMessage('⚠️ Please enter a title');
      return;
    }

    final lat = double.tryParse(_latController.text);
    final lon = double.tryParse(_lonController.text);

    if (lat == null || lon == null) {
      _showMessage('⚠️ Please enter valid coordinates');
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      bool success;

      if (_isEditMode && widget.existingEntity != null) {
        // Update existing entity (WITH IMAGE)
        success = await _apiService.updateEntity(
          id: widget.existingEntity!.id!,
          title: _titleController.text.trim(),
          lat: lat,
          lon: lon,
          image: _selectedImage, // NEW: Include image in update
        );
      } else {
        // Create new entity (WITH IMAGE)
        success = await _apiService.createEntity(
          title: _titleController.text.trim(),
          lat: lat,
          lon: lon,
          image: _selectedImage, // NEW: Include image in create
        );
      }

      if (mounted) {
        if (success) {
          final action = _isEditMode ? 'updated' : 'created';
          _showMessage('✅ Entity $action successfully!');
          Navigator.pop(context, true);
        } else {
          final action = _isEditMode ? 'update' : 'create';
          _showMessage('❌ Failed to $action entity');
        }
      }
    } catch (e) {
      if (mounted) {
        _showMessage('❌ Error: $e');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditMode ? 'Edit Entity' : 'Add Entity'),
        backgroundColor: Colors.blue[700],
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // NEW: Image Section
            Container(
              height: 200,
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey!),
              ),
              child: _selectedImage != null
                  ? Stack(
                      children: [
                        // Display selected image
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.file(
                            _selectedImage!,
                            width: double.infinity,
                            height: 200,
                            fit: BoxFit.cover,
                          ),
                        ),
                        // Remove image button
                        Positioned(
                          top: 8,
                          right: 8,
                          child: CircleAvatar(
                            backgroundColor: Colors.red,
                            radius: 16,
                            child: IconButton(
                              icon: const Icon(Icons.close,
                                  color: Colors.white, size: 16),
                              onPressed: () {
                                setState(() {
                                  _selectedImage = null;
                                });
                              },
                            ),
                          ),
                        ),
                      ],
                    )
                  : _isEditMode && widget.existingEntity!.hasImage
                      ? Stack(
                          children: [
                            // Display existing image
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: CachedNetworkImage(
                                imageUrl: widget.existingEntity!.fullImageUrl,
                                width: double.infinity,
                                height: 200,
                                fit: BoxFit.cover,
                                placeholder: (context, url) => Container(
                                  color: Colors.grey[200],
                                  child: const Center(
                                      child: CircularProgressIndicator()),
                                ),
                                errorWidget: (context, url, error) => Container(
                                  color: Colors.grey,
                                  child:
                                      const Icon(Icons.broken_image, size: 48),
                                ),
                              ),
                            ),
                            // Change image overlay
                            Positioned(
                              bottom: 8,
                              right: 8,
                              child: FloatingActionButton(
                                mini: true,
                                onPressed: _showImagePickerDialog,
                                backgroundColor: Colors.blue[700],
                                child: const Icon(Icons.edit,
                                    color: Colors.white, size: 16),
                              ),
                            ),
                          ],
                        )
                      : InkWell(
                          onTap: _showImagePickerDialog,
                          child: const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.add_a_photo,
                                  size: 48, color: Colors.grey),
                              SizedBox(height: 8),
                              Text(
                                'Tap to add image',
                                style:
                                    TextStyle(color: Colors.grey, fontSize: 16),
                              ),
                            ],
                          ),
                        ),
            ),
            const SizedBox(height: 24),

            // Title Input
            TextField(
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: 'Title *',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.title),
                hintText: 'Enter entity name',
              ),
            ),
            const SizedBox(height: 16),

            // Latitude Input
            TextField(
              controller: _latController,
              decoration: const InputDecoration(
                labelText: 'Latitude *',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.location_on),
                hintText: 'Enter latitude coordinate',
              ),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 16),

            // Longitude Input
            TextField(
              controller: _lonController,
              decoration: const InputDecoration(
                labelText: 'Longitude *',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.location_on),
                hintText: 'Enter longitude coordinate',
              ),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 24),

            // NEW: Location Info Card
            if (widget.tappedLocation != null)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange[50],
                  border: Border.all(color: Colors.orange),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.touch_app, color: Colors.orange),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Using tapped map location\n${widget.tappedLocation!.latitude.toStringAsFixed(6)}, ${widget.tappedLocation!.longitude.toStringAsFixed(6)}',
                        style: TextStyle(color: Colors.orange[800]),
                      ),
                    ),
                  ],
                ),
              )
            else
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue[1],
                  border: Border.all(color: Colors.blue!),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info, color: Colors.blue),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _isEditMode
                            ? 'Editing: ${widget.existingEntity!.title}'
                            : 'Tip: Tap on the map to select coordinates automatically',
                        style: TextStyle(color: Colors.blue[700]),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 24),

            // Submit Button
            SizedBox(
              height: 50,
              child: ElevatedButton(
                onPressed: _isSubmitting ? null : _submitEntity,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue[700],
                  foregroundColor: Colors.white,
                ),
                child: _isSubmitting
                    ? const CircularProgressIndicator(color: Colors.white)
                    : Text(
                        _isEditMode ? 'Update Entity' : 'Create Entity',
                        style: const TextStyle(fontSize: 16),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Entity List Screen - Shows all entities in a list (WITH IMAGES)
class EntityListScreen extends StatefulWidget {
  const EntityListScreen({Key? key}) : super(key: key);

  @override
  State<EntityListScreen> createState() => _EntityListScreenState();
}

class _EntityListScreenState extends State<EntityListScreen> {
  final ApiService _apiService = ApiService();
  List<Entity> _entities = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadEntities();
  }

  void _loadEntities() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final entities = await _apiService.getEntities();
      if (mounted) {
        setState(() {
          _entities = entities;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Entity List (${_entities.length})'),
        backgroundColor: Colors.blue[700],
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadEntities,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _entities.isEmpty
              ? const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.inbox, size: 64, color: Colors.grey),
                      SizedBox(height: 16),
                      Text('No entities found', style: TextStyle(fontSize: 18)),
                      Text('Try adding some entities!'),
                    ],
                  ),
                )
              : ListView.builder(
                  itemCount: _entities.length,
                  itemBuilder: (context, index) {
                    final entity = _entities[index];
                    return Card(
                      margin: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 4),
                      child: ListTile(
                        // NEW: Show image thumbnail or default avatar
                        leading: entity.hasImage
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: CachedNetworkImage(
                                  imageUrl: entity.fullImageUrl,
                                  width: 56,
                                  height: 56,
                                  fit: BoxFit.cover,
                                  placeholder: (context, url) => Container(
                                    color: Colors.grey[200],
                                    child: const Icon(Icons.image),
                                  ),
                                  errorWidget: (context, url, error) =>
                                      Container(
                                    color: Colors.grey,
                                    child: const Icon(Icons.broken_image),
                                  ),
                                ),
                              )
                            : CircleAvatar(
                                backgroundColor: Colors.red,
                                child: Text(
                                  entity.title.isNotEmpty
                                      ? entity.title[0].toUpperCase()
                                      : '?',
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold),
                                ),
                              ),
                        title: Text(
                          entity.title,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(
                          'Lat: ${entity.lat.toStringAsFixed(4)}, Lon: ${entity.lon.toStringAsFixed(4)}',
                        ),
                        trailing: entity.hasImage
                            ? const Icon(Icons.image, color: Colors.blue)
                            : null,
                        onTap: () => _showEntityDetails(entity),
                      ),
                    );
                  },
                ),
    );
  }

  void _showEntityDetails(Entity entity) {
    showDialog(
      context: context,
      builder: (context) => EntityDetailDialog(
        entity: entity,
        onUpdate: _loadEntities,
        onDelete: _loadEntities,
      ),
    );
  }
}

/// Entity Detail Dialog - Shows entity details with edit/delete options (WITH IMAGES)
class EntityDetailDialog extends StatelessWidget {
  final Entity entity;
  final VoidCallback onUpdate;
  final VoidCallback onDelete;

  const EntityDetailDialog({
    Key? key,
    required this.entity,
    required this.onUpdate,
    required this.onDelete,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 400, maxHeight: 600),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // NEW: Image section (if entity has image)
            if (entity.hasImage)
              Container(
                height: 200,
                decoration: const BoxDecoration(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
                ),
                child: ClipRRect(
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(12)),
                  child: CachedNetworkImage(
                    imageUrl: entity.fullImageUrl,
                    fit: BoxFit.cover,
                    placeholder: (context, url) => Container(
                      color: Colors.grey[200],
                      child: const Center(child: CircularProgressIndicator()),
                    ),
                    errorWidget: (context, url, error) => Container(
                      color: Colors.grey,
                      child: const Icon(Icons.broken_image, size: 48),
                    ),
                  ),
                ),
              ),

            // Content section
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entity.title,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),

                  _buildInfoRow(Icons.location_on, 'Latitude',
                      entity.lat.toStringAsFixed(6)),
                  const SizedBox(height: 8),
                  _buildInfoRow(Icons.location_on, 'Longitude',
                      entity.lon.toStringAsFixed(6)),
                  const SizedBox(height: 8),
                  _buildInfoRow(
                      Icons.image, 'Image', entity.hasImage ? 'Yes' : 'No'),

                  const SizedBox(height: 24),

                  // Action buttons
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Close'),
                      ),
                      if (entity.id != null)
                        ElevatedButton(
                          onPressed: () async {
                            Navigator.pop(context);
                            final result = await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                    EntityFormScreen(existingEntity: entity),
                              ),
                            );
                            if (result == true) {
                              onUpdate();
                            }
                          },
                          child: const Text('Edit'),
                        ),
                      if (entity.id != null)
                        TextButton(
                          onPressed: () => _confirmDelete(context),
                          style:
                              TextButton.styleFrom(foregroundColor: Colors.red),
                          child: const Text('Delete'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.grey[600]),
        const SizedBox(width: 8),
        Text(
          '$label: ',
          style: TextStyle(
            color: Colors.grey,
            fontWeight: FontWeight.w500,
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w500),
          ),
        ),
      ],
    );
  }

  void _confirmDelete(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Entity'),
        content: Text('Are you sure you want to delete "${entity.title}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              Navigator.pop(context);
              await _deleteEntity(context);
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteEntity(BuildContext context) async {
    try {
      final apiService = ApiService();
      final success = await apiService.deleteEntity(entity.id!);

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(success
                ? '✅ Entity deleted successfully'
                : '❌ Failed to delete entity'),
          ),
        );

        if (success) {
          onDelete();
        }
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('❌ Error: $e')),
        );
      }
    }
  }
}

/// App Navigation Drawer
class AppDrawer extends StatelessWidget {
  const AppDrawer({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          const DrawerHeader(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.blue, Colors.blueAccent],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Icon(Icons.map, size: 40, color: Colors.white),
                SizedBox(height: 8),
                Text(
                  'Geographic Entities',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  'Complete CRUD + Photos',
                  style: TextStyle(color: Colors.white70, fontSize: 14),
                ),
              ],
            ),
          ),
          ListTile(
            leading: const Icon(Icons.map, color: Colors.blue),
            title: const Text('Map View'),
            subtitle: const Text('Tap map to select location'),
            onTap: () {
              Navigator.pop(context);
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (context) => const MapScreen()),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.add_location, color: Colors.green),
            title: const Text('Add Entity'),
            subtitle: const Text('Create with photos'),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (context) => const EntityFormScreen()),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.list, color: Colors.orange),
            title: const Text('Entity List'),
            subtitle: const Text('View, edit, delete with images'),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (context) => const EntityListScreen()),
              );
            },
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.info, color: Colors.grey),
            title: const Text('About'),
            subtitle: const Text('Complete app features'),
            onTap: () {
              Navigator.pop(context);
              showAboutDialog(
                context: context,
                applicationName: 'Geographic Entities',
                applicationVersion: '1.0.0',
                applicationIcon: const Icon(Icons.map, size: 32),
                children: const [
                  Text('Complete CRUD app with photos and map interaction.'),
                  SizedBox(height: 8),
                  Text('Features:'),
                  Text('• Tap map to select coordinates'),
                  Text('• Add/edit photos with entities'),
                  Text('• View images in details'),
                  Text('• Complete CRUD operations'),
                  Text('• Beautiful image galleries'),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
