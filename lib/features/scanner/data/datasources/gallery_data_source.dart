import 'package:image_picker/image_picker.dart';

/// Narrow source for a single system-selected image.
abstract interface class GalleryDataSource {
  /// Opens the platform image picker.
  Future<XFile?> pickPage();

  /// Recovers a picker result after Android activity recreation.
  Future<XFile?> recoverInterruptedPick();
}

/// Production gallery adapter backed by Flutter's system-aware image picker.
final class ImagePickerGalleryDataSource implements GalleryDataSource {
  /// Creates the adapter around an optional picker instance.
  ImagePickerGalleryDataSource({ImagePicker? picker})
    : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<XFile?> pickPage() {
    return _picker.pickImage(
      source: ImageSource.gallery,
      requestFullMetadata: false,
    );
  }

  @override
  Future<XFile?> recoverInterruptedPick() async {
    final response = await _picker.retrieveLostData();
    if (response.isEmpty) {
      return null;
    }
    if (response.exception case final exception?) {
      throw exception;
    }
    return response.file;
  }
}
