// ============================================================
// ocr_service.dart
// On-device OCR using Google ML Kit for images, with a PDF
// → PNG → OCR pipeline for PDF timetables.
// ============================================================

import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:pdfx/pdfx.dart';

class OcrService {
  final TextRecognizer _textRecognizer = TextRecognizer();

  /// Extract text from a plain image file (jpg / png).
  Future<String> extractTextFromImage(String imagePath) async {
    try {
      final inputImage = InputImage.fromFilePath(imagePath);
      final RecognizedText recognizedText =
          await _textRecognizer.processImage(inputImage);
      return recognizedText.text;
    } catch (e) {
      debugPrint('Image OCR Error: $e');
      return '';
    }
  }

  /// Convert the first page of a PDF to a PNG and run OCR on it.
  Future<String> extractTextFromPdf(String pdfPath) async {
    PdfDocument? document;
    PdfPage? page;
    File? imageFile;

    try {
      document = await PdfDocument.openFile(pdfPath);
      if (document.pagesCount < 1) return '';

      page = await document.getPage(1);
      final pageImage = await page.render(
        width: page.width * 4,
        height: page.height * 4,
        format: PdfPageImageFormat.png,
      );

      if (pageImage == null) return '';

      final tempPath =
          '${Directory.systemTemp.path}/pdf_page_${DateTime.now().millisecondsSinceEpoch}.png';
      imageFile = File(tempPath);
      await imageFile.writeAsBytes(pageImage.bytes, flush: true);

      return extractTextFromImage(tempPath);
    } catch (e) {
      debugPrint('PDF OCR Error: $e');
      return '';
    } finally {
      await page?.close();
      await document?.close();
      if (imageFile != null && await imageFile.exists()) {
        await imageFile.delete();
      }
    }
  }

  void dispose() {
    _textRecognizer.close();
  }
}
