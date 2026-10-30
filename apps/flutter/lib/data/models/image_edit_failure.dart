class GifCropException implements Exception {
  const GifCropException(this.message);
  final String message;
  @override
  String toString() => message;
}
