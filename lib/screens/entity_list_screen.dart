import 'package:flutter/material.dart';
import '../models/entity.dart';
import '../services/api_service.dart';
import '../widgets/safe_image.dart';
import 'entity_form_screen.dart';

class EntityListScreen extends StatefulWidget {
  const EntityListScreen({super.key});

  @override
  State<EntityListScreen> createState() => _EntityListScreenState();
}

class _EntityListScreenState extends State<EntityListScreen> {
  late Future<List<Entity>> _entitiesFuture;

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

  void _forceRefresh() {
    setState(() {
      _entitiesFuture = ApiService().refreshEntities();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Entities'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadEntities,
            tooltip: 'Refresh from cache',
          ),
          IconButton(
            icon: const Icon(Icons.cloud_download),
            onPressed: _forceRefresh,
            tooltip: 'Force refresh from API',
          ),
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
          return ListView.builder(
            itemCount: entities.length,
            itemBuilder: (context, index) {
              final entity = entities[index];
              return ListTile(
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SafeImage(
                    imageUrl: entity.safeImageUrl,
                    width: 50,
                    height: 50,
                    fit: BoxFit.cover,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                title: Text(entity.title),
                subtitle: Text('Lat: ${entity.lat}, Lng: ${entity.lon}'),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => EntityFormScreen(entity: entity),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const EntityFormScreen()),
          );
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}
