class PickedFileData {
  final List<int> bytes;
  final String filename;
  final String? mimeType;

  PickedFileData({
    required this.bytes,
    required this.filename,
    this.mimeType,
  });
}

/// Non-web platforms: return null (feature unavailable).
Future<PickedFileData?> pickImageFile() async {
  return null;
}
