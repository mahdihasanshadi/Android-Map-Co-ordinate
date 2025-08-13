import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/api_service.dart';
import '../models/entity.dart';

class EntityFormScreen extends StatefulWidget {
  final Entity? entity;
  const EntityFormScreen({super.key, this.entity});

  @override
  State<EntityFormScreen> createState() => _EntityFormScreenState();
}

class _EntityFormScreenState extends State<EntityFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _titleController;
  late TextEditingController _latController;
  late TextEditingController _lonController;
  File? _imageFile;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.entity?.title ?? '');
    _latController = TextEditingController(
      text: widget.entity?.lat.toString() ?? '',
    );
    _lonController = TextEditingController(
      text: widget.entity?.lon.toString() ?? '',
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _latController.dispose();
    _lonController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);
    if (pickedFile != null) {
      setState(() {
        _imageFile = File(pickedFile.path);
      });
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    
    // Check if image is required for new entities
    if (widget.entity == null && _imageFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select an image')),
      );
      return;
    }
    
    setState(() => _loading = true);
    try {
      if (widget.entity == null) {
        // Create
        await ApiService().createEntity(
          title: _titleController.text,
          lat: double.parse(_latController.text),
          lon: double.parse(_lonController.text),
          imageFile: _imageFile!,
        );
      } else {
        // Update
        await ApiService().updateEntity(
          id: widget.entity!.id,
          title: _titleController.text,
          lat: double.parse(_latController.text),
          lon: double.parse(_lonController.text),
          imageFile: _imageFile,
        );
      }
      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.entity == null ? 'Add Entity' : 'Edit Entity'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(labelText: 'Title'),
                validator: (v) => v == null || v.isEmpty ? 'Enter title' : null,
              ),
              TextFormField(
                controller: _latController,
                decoration: const InputDecoration(labelText: 'Latitude'),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                validator: (v) {
                  if (v == null || v.isEmpty) return 'Enter latitude';
                  final lat = double.tryParse(v);
                  if (lat == null) return 'Enter a valid number';
                  if (lat < -90 || lat > 90) return 'Latitude must be between -90 and 90';
                  return null;
                },
              ),
              TextFormField(
                controller: _lonController,
                decoration: const InputDecoration(labelText: 'Longitude'),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                validator: (v) {
                  if (v == null || v.isEmpty) return 'Enter longitude';
                  final lon = double.tryParse(v);
                  if (lon == null) return 'Enter a valid number';
                  if (lon < -180 || lon > 180) return 'Longitude must be between -180 and 180';
                  return null;
                },
              ),
              const SizedBox(height: 16),
              _imageFile != null
                  ? Image.file(_imageFile!, height: 150)
                  : widget.entity?.image != null
                  ? Image.network(
                      widget.entity!.fullImageUrl,
                      height: 150,
                      errorBuilder: (context, error, stackTrace) {
                        return const Icon(Icons.error, size: 150);
                      },
                    )
                  : const SizedBox.shrink(),
              ElevatedButton.icon(
                icon: const Icon(Icons.image),
                label: const Text('Pick Image'),
                onPressed: _pickImage,
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _loading ? null : _submit,
                child: Text(
                  _loading
                      ? 'Saving...'
                      : (widget.entity == null ? 'Create' : 'Update'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
