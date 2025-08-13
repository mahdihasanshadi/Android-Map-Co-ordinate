# SafeImage Widget

This widget provides safe image loading with automatic fallback to placeholder images when images fail to load or are missing.

## Features

- **Automatic Error Handling**: Prevents app crashes from image decoding errors
- **Placeholder Images**: Shows a default icon when images are missing or invalid
- **Smart URL Validation**: Automatically detects and handles invalid image URLs
- **Caching Support**: Uses cached_network_image for better performance
- **Customizable**: Supports custom placeholders and error widgets

## Usage

### Basic Usage

```dart
import '../widgets/safe_image.dart';

SafeImage(
  imageUrl: entity.safeImageUrl,
  width: 100,
  height: 100,
)
```

### With Custom Placeholder

```dart
SafeImage(
  imageUrl: entity.safeImageUrl,
  width: 100,
  height: 100,
  placeholder: CircularProgressIndicator(),
)
```

### With Custom Error Widget

```dart
SafeImage(
  imageUrl: entity.safeImageUrl,
  width: 100,
  height: 100,
  errorWidget: Icon(Icons.broken_image, color: Colors.red),
)
```

## Entity Model Integration

The Entity model now includes several helper methods for safe image handling:

- `safeImageUrl`: Returns a safe URL that won't cause decoding errors
- `hasValidImage`: Boolean indicating if the entity has a valid image
- `fullImageUrl`: Full URL with fallback to placeholder

## How It Prevents Errors

1. **URL Validation**: Checks if image URLs are empty, null, or invalid
2. **Automatic Fallback**: Shows a built-in map icon for invalid URLs
3. **Error Handling**: Catches and handles image loading failures gracefully
4. **API Filtering**: Filters out entities with invalid images at the API level
5. **Local Icons**: Uses Flutter's built-in map icon instead of external placeholder images

## Placeholder Image

The default placeholder shows a blue container with a map icon. This is built into the SafeImage widget and doesn't require external assets. You can customize this by:

1. Using custom placeholder widgets in the SafeImage widget
2. Modifying the `_buildPlaceholder()` method in the widget
3. Adding your own placeholder image assets

## Dependencies

- `cached_network_image: ^3.3.1` (already included in your project)
- `flutter/material.dart`

## Alternative

If you prefer not to use cached_network_image, use `SimpleSafeImage` instead:

```dart
SimpleSafeImage(
  imageUrl: entity.safeImageUrl,
  width: 100,
  height: 100,
)
```
