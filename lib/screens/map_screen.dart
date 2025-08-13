import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../models/entity.dart';
import '../services/api_service.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  late Future<List<Entity>> _entitiesFuture;
  final LatLng bangladeshCenter = const LatLng(23.6850, 90.3563);

  @override
  void initState() {
    super.initState();
    _loadEntities();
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
        title: const Text('Map View'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadEntities),
        ],
      ),
      body: FutureBuilder<List<Entity>>(
        future: _entitiesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          } else if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(child: Text('No entities found.'));
          }
          final entities = snapshot.data!;
          // log the entities
          print('entities:');
          print(entities);
          Set<Marker> markers = entities
              .map(
                (entity) => Marker(
                  markerId: MarkerId(entity.id.toString()),
                  position: LatLng(entity.lat, entity.lon),
                  infoWindow: InfoWindow(title: entity.title),
                ),
              )
              .toSet();
          return GoogleMap(
            initialCameraPosition: CameraPosition(
              target: bangladeshCenter,
              zoom: 7,
            ),
            markers: markers,
          );
        },
      ),
    );
  }
}
