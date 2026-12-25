import 'package:image_picker/image_picker.dart';

enum PhotoSource { camera, gallery }

class PhotoPickerFailure implements Exception {
  const PhotoPickerFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

abstract class PhotoPickerService {
  Future<String?> pickPhoto(PhotoSource source);
}

class ImagePickerPhotoService implements PhotoPickerService {
  ImagePickerPhotoService({ImagePicker? picker})
    : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<String?> pickPhoto(PhotoSource source) async {
    try {
      final file = await _picker.pickImage(
        source: source == PhotoSource.camera
            ? ImageSource.camera
            : ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 82,
      );
      return file?.path;
    } catch (error) {
      final text = error.toString().toLowerCase();
      if (text.contains('camera') && text.contains('access')) {
        throw const PhotoPickerFailure(
          'Camera permission denied. Allow camera access in App Settings.',
        );
      }
      if (text.contains('photo') && text.contains('access')) {
        throw const PhotoPickerFailure(
          'Gallery permission denied. Allow photo access in App Settings.',
        );
      }
      throw PhotoPickerFailure(
        source == PhotoSource.camera
            ? 'Could not open the camera on this device.'
            : 'Could not open the photo gallery on this device.',
      );
    }
  }
}
