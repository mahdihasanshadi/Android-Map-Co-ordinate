import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';

class SafeImage extends StatelessWidget {
  final String imageUrl;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Widget? placeholder;
  final Widget? errorWidget;
  final BorderRadius? borderRadius;

  const SafeImage({
    Key? key,
    required this.imageUrl,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.placeholder,
    this.errorWidget,
    this.borderRadius,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // If no image URL or invalid URL, show placeholder
    if (imageUrl.isEmpty || imageUrl == 'null' || imageUrl == 'images/') {
      return _buildPlaceholder();
    }

    // Check if it's a network image
    if (imageUrl.startsWith('http')) {
      return _buildNetworkImage();
    }

    // For local images, try to load them but have fallback
    return _buildLocalImage();
  }

  Widget _buildNetworkImage() {
    return ClipRRect(
      borderRadius: borderRadius ?? BorderRadius.zero,
      child: CachedNetworkImage(
        imageUrl: imageUrl,
        width: width,
        height: height,
        fit: fit,
        placeholder: (context, url) => placeholder ?? _buildPlaceholder(),
        errorWidget: (context, url, error) =>
            errorWidget ?? _buildPlaceholder(),
        // Add retry mechanism
        httpHeaders: const {'User-Agent': 'Flutter App'},
      ),
    );
  }

  Widget _buildLocalImage() {
    // For local images, we'll use a simple Image.network with error handling
    // This assumes the local images are served via HTTP
    return ClipRRect(
      borderRadius: borderRadius ?? BorderRadius.zero,
      child: Image.network(
        imageUrl,
        width: width,
        height: height,
        fit: fit,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return placeholder ?? _buildPlaceholder();
        },
        errorBuilder: (context, error, stackTrace) {
          return errorWidget ?? _buildPlaceholder();
        },
      ),
    );
  }

  Widget _buildPlaceholder() {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.blue[50],
        borderRadius: borderRadius,
      ),
      child: Icon(
        Icons.map,
        size: (width ?? 100) * 0.4,
        color: Colors.blue[600],
      ),
    );
  }
}

// Alternative simple version without external dependencies
class SimpleSafeImage extends StatelessWidget {
  final String imageUrl;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;

  const SimpleSafeImage({
    Key? key,
    required this.imageUrl,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // If no image URL or invalid URL, show placeholder
    if (imageUrl.isEmpty || imageUrl == 'null' || imageUrl == 'images/') {
      return _buildPlaceholder();
    }

    return ClipRRect(
      borderRadius: borderRadius ?? BorderRadius.zero,
      child: Image.network(
        imageUrl,
        width: width,
        height: height,
        fit: fit,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return _buildPlaceholder();
        },
        errorBuilder: (context, error, stackTrace) {
          return _buildPlaceholder();
        },
      ),
    );
  }

  Widget _buildPlaceholder() {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.blue[50],
        borderRadius: borderRadius,
      ),
      child: Icon(
        Icons.map,
        size: (width ?? 100) * 0.4,
        color: Colors.blue[600],
      ),
    );
  }
}
