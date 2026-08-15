class ProcessResult {
  final bool success;
  final String? outputPath;
  final String? error;

  const ProcessResult({
    required this.success,
    this.outputPath,
    this.error,
  });
}
