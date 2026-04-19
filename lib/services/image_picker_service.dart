// ============================================================
// image_picker_service.dart
// File-picker wrapper for images, documents, and any OCR-able
// file type used by the timetable scanner.
// ============================================================

import 'package:file_picker/file_picker.dart';

class ImagePickerService {
  /// Pick a single image (jpg / jpeg / png).
  Future<String?> pickImage() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        allowMultiple: false,
      );
      if (result == null || result.files.isEmpty) return null;
      return result.files.single.path;
    } catch (_) {
      return null;
    }
  }

  /// Pick a single document (pdf / doc / docx).
  Future<String?> pickDocument() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'doc', 'docx'],
        allowMultiple: false,
      );
      if (result == null || result.files.isEmpty) return null;
      return result.files.single.path;
    } catch (_) {
      return null;
    }
  }

  /// Pick any file that the OCR pipeline can handle.
  Future<String?> pickAnyFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf', 'doc', 'docx'],
        allowMultiple: false,
      );
      if (result == null || result.files.isEmpty) return null;
      return result.files.single.path;
    } catch (_) {
      return null;
    }
  }
}
