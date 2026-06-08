import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/api_constants.dart';
import '../../data/providers/providers.dart';

// In-memory cached access token to avoid hitting secure storage
// for every image render (which causes visible delay on lists).
String? _cachedAccessToken;

Future<Map<String, String>?> _getCachedHeaders(WidgetRef ref) async {
  if (_cachedAccessToken != null) {
    return {'Authorization': 'Bearer $_cachedAccessToken'};
  }
  final tokens = ref.read(tokenStorageProvider);
  final access = await tokens.getAccess();
  if (access == null) return null;
  _cachedAccessToken = access;
  return {'Authorization': 'Bearer $access'};
}

/// Call this on logout / token refresh to invalidate the cached headers.
void invalidateAuthImageCache() {
  _cachedAccessToken = null;
}

/// Helper to resolve a file URL (relative or absolute) and provide
/// auth headers when needed (for /api/files/* protected endpoints).
class AuthImage extends ConsumerWidget {
  final String url;
  final BoxFit fit;
  final double? width;
  final double? height;
  final Widget? errorWidget;
  final Widget? placeholder;

  const AuthImage({
    super.key,
    required this.url,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.errorWidget,
    this.placeholder,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fullUrl = url.startsWith('http') ? url : '${ApiConstants.baseUrl}$url';
    final needsAuth = fullUrl.contains('/api/files/');

    if (!needsAuth) {
      return CachedNetworkImage(
        imageUrl: fullUrl,
        fit: fit,
        width: width,
        height: height,
        placeholder: (_, __) =>
            placeholder ?? Container(color: Colors.grey.shade100),
        errorWidget: (_, __, ___) =>
            errorWidget ?? Container(color: Colors.grey.shade200),
      );
    }

    // Fast path: token already cached, render image directly.
    if (_cachedAccessToken != null) {
      return CachedNetworkImage(
        imageUrl: fullUrl,
        fit: fit,
        width: width,
        height: height,
        httpHeaders: {'Authorization': 'Bearer $_cachedAccessToken'},
        placeholder: (_, __) =>
            placeholder ?? Container(color: Colors.grey.shade100),
        errorWidget: (_, __, ___) =>
            errorWidget ?? Container(color: Colors.grey.shade200),
      );
    }

    // Slow path (first call): warm the cache then render.
    return FutureBuilder<Map<String, String>?>(
      future: _getCachedHeaders(ref),
      builder: (ctx, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return SizedBox(
            width: width,
            height: height,
            child: placeholder ?? Container(color: Colors.grey.shade100),
          );
        }
        return CachedNetworkImage(
          imageUrl: fullUrl,
          fit: fit,
          width: width,
          height: height,
          httpHeaders: snap.data,
          placeholder: (_, __) =>
              placeholder ?? Container(color: Colors.grey.shade100),
          errorWidget: (_, __, ___) =>
              errorWidget ?? Container(color: Colors.grey.shade200),
        );
      },
    );
  }
}

/// Helper to get an ImageProvider for use in CircleAvatar / DecorationImage
/// that includes auth headers when needed.
Future<ImageProvider?> buildAuthImageProvider(WidgetRef ref, String url) async {
  final fullUrl = url.startsWith('http') ? url : '${ApiConstants.baseUrl}$url';
  final needsAuth = fullUrl.contains('/api/files/');
  Map<String, String>? headers;
  if (needsAuth) {
    headers = await _getCachedHeaders(ref);
  }
  return CachedNetworkImageProvider(fullUrl, headers: headers);
}
