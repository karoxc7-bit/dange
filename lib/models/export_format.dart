/// User-selected file format for processed audio export.
enum ExportFormat {
  mp3('mp3', 'audio/mpeg'),
  wav('wav', 'audio/wav');

  const ExportFormat(this.extension, this.mimeType);

  final String extension;
  final String mimeType;

  String get label => extension.toUpperCase();

  static ExportFormat fromCode(String? code) {
    return ExportFormat.values.firstWhere(
      (f) => f.extension == code,
      orElse: () => ExportFormat.mp3,
    );
  }
}
