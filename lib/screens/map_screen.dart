import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../models/entity.dart';
import '../services/api_service.dart';
import '../services/connectivity_service.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  late Future<List<Entity>> _entitiesFuture;
  final LatLng bangladeshCenter = const LatLng(23.6850, 90.3563);
  final ConnectivityService _connectivityService = ConnectivityService();
  bool _isOnline = true;

  @override
  void initState() {
    super.initState();
    _checkConnectivity();
    _loadEntities();
  }

  Future<void> _checkConnectivity() async {
    final isConnected = await _connectivityService.checkConnectivity();
    setState(() {
      _isOnline = isConnected;
    });
  }

  void _loadEntities() {
    setState(() {
      _entitiesFuture = ApiService().fetchEntities();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isOnline ? 'Map View' : 'Map View (Offline)'),
        backgroundColor: _isOnline ? null : Colors.orange,
        actions: [
          IconButton(
            icon: Icon(_isOnline ? Icons.wifi : Icons.wifi_off),
            onPressed: _checkConnectivity,
          ),
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadEntities),
        ],
      ),
      body: FutureBuilder<List<Entity>>(
        future: _entitiesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          } else if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    _isOnline ? Icons.error : Icons.wifi_off,
                    size: 64,
                    color: _isOnline ? Colors.red : Colors.orange,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _isOnline ? 'Error loading map' : 'No internet connection',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _isOnline
                        ? 'Please check your connection and try again'
                        : 'Map will show cached data when available',
                    textAlign: TextAlign.center,
                  ),
                  if (!_isOnline) ...[
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: _checkConnectivity,
                      child: const Text('Check Connection'),
                    ),
                  ],
                ],
              ),
            );
          } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.map_outlined, size: 64, color: Colors.grey),
                  const SizedBox(height: 16),
                  Text(
                    'No locations found',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _isOnline
                        ? 'Add some locations to see them on the map'
                        : 'No cached locations available offline',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            );
          }

          final entities = snapshot.data!;
          final markers = entities
              .map(
                (entity) => Marker(
                  markerId: MarkerId(entity.id.toString()),
                  position: LatLng(entity.lat, entity.lon),
                  infoWindow: InfoWindow(
                    title: entity.title,
                    snippet:
                        '${entity.lat.toStringAsFixed(4)}, ${entity.lon.toStringAsFixed(4)}',
                  ),
                ),
              )
              .toSet();

          return Stack(
            children: [
              GoogleMap(
                initialCameraPosition: CameraPosition(
                  target: bangladeshCenter,
                  zoom: 7,
                ),
                markers: markers,
                onMapCreated: (GoogleMapController controller) {
                  // Map created successfully
                },
              ),
              if (!_isOnline)
                Positioned(
                  top: 16,
                  left: 16,
                  right: 16,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.orange.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.wifi_off, color: Colors.white),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Offline Mode - Showing cached locations',
                            style: TextStyle(color: Colors.white),
                          ),
                        ),
                        IconButton(
                          icon: Icon(Icons.close, color: Colors.white),
                          onPressed: () {
                            // Hide the banner
                          },
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
