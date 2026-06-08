import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/theme/app_theme.dart';

/// Shows a bottom sheet that lets the user choose between the camera and the
/// gallery, then picks an image from the chosen source.
///
/// Returns the picked [XFile], or `null` if the user cancelled (closed the
/// sheet or didn't capture/select anything).
Future<XFile?> pickImageWithSource(
  BuildContext context, {
  double maxWidth = 2000,
  int imageQuality = 85,
}) async {
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 10),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.border,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 6),
          ListTile(
            leading: const Icon(Icons.camera_alt_outlined,
                color: AppColors.primary),
            title: const Text(
              'التقاط بالكاميرا',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            onTap: () => Navigator.pop(ctx, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined,
                color: AppColors.primary),
            title: const Text(
              'اختيار من المعرض',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            onTap: () => Navigator.pop(ctx, ImageSource.gallery),
          ),
          const SizedBox(height: 10),
        ],
      ),
    ),
  );
  if (source == null) return null;
  try {
    final picker = ImagePicker();
    return await picker.pickImage(
      source: source,
      maxWidth: maxWidth,
      imageQuality: imageQuality,
    );
  } catch (_) {
    return null;
  }
}
