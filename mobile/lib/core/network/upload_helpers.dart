import 'package:dio/dio.dart';

/// Builds a [MultipartFile] for an image upload with an explicit content-type
/// and a clean filename extension.
///
/// Why this exists: dio defaults a file's content-type to
/// `application/octet-stream` whenever it can't infer one from the filename
/// (e.g. Samsung gallery / camera paths that have no usable extension). The
/// backend then rejects it as `invalid_image_type`. Since [image_picker]
/// re-encodes picks to JPEG (we always pass `imageQuality`), declaring the
/// type explicitly is both correct and reliable.
Future<MultipartFile> imageMultipart(String path) async {
  final lower = path.toLowerCase();
  String subtype;
  String ext;
  if (lower.endsWith('.png')) {
    subtype = 'png';
    ext = 'png';
  } else if (lower.endsWith('.webp')) {
    subtype = 'webp';
    ext = 'webp';
  } else if (lower.endsWith('.heic')) {
    subtype = 'heic';
    ext = 'heic';
  } else if (lower.endsWith('.heif')) {
    subtype = 'heif';
    ext = 'heif';
  } else {
    // image_picker re-encodes picks to JPEG, so this is the common path.
    subtype = 'jpeg';
    ext = 'jpg';
  }
  return MultipartFile.fromFile(
    path,
    filename: 'upload.$ext',
    contentType: DioMediaType('image', subtype),
  );
}
