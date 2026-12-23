/// Only tools that exist are listed. A category appears with its first tool.
enum ToolCategory {
  images,
  video,
  audio,
  network,
  pdf,
  text,
  downloads,
  utilities,
  device,
}

enum Tool {
  crop(ToolCategory.images, '/images/crop'),
  compress(ToolCategory.images, '/images/compress'),
  resize(ToolCategory.images, '/images/resize'),
  convert(ToolCategory.images, '/images/convert'),
  rotate(ToolCategory.images, '/images/rotate'),
  watermark(ToolCategory.images, '/images/watermark'),
  background(ToolCategory.images, '/images/background'),
  metadata(ToolCategory.images, '/images/metadata'),
  workflow(ToolCategory.images, '/images/workflow'),
  videoCompress(ToolCategory.video, '/video/compress'),
  videoResize(ToolCategory.video, '/video/resize'),
  videoConvert(ToolCategory.video, '/video/convert'),
  videoGif(ToolCategory.video, '/video/gif'),
  videoAudio(ToolCategory.video, '/video/audio'),
  videoMerge(ToolCategory.video, '/video/merge'),
  videoDetails(ToolCategory.video, '/video/info'),
  audioTrim(ToolCategory.audio, '/audio/trim'),
  audioConvert(ToolCategory.audio, '/audio/convert'),
  audioMerge(ToolCategory.audio, '/audio/merge'),
  speedTest(ToolCategory.network, '/network/speed'),
  networkInfo(ToolCategory.network, '/network/info'),
  dnsLookup(ToolCategory.network, '/network/dns'),
  connectionMonitor(ToolCategory.network, '/network/monitor'),
  imagesToPdf(ToolCategory.pdf, '/pdf/images'),
  pdfToImages(ToolCategory.pdf, '/pdf/pages'),
  mergePdf(ToolCategory.pdf, '/pdf/merge'),
  compressPdf(ToolCategory.pdf, '/pdf/compress'),
  reorderPdf(ToolCategory.pdf, '/pdf/reorder'),
  extractPdf(ToolCategory.pdf, '/pdf/extract'),
  protectPdf(ToolCategory.pdf, '/pdf/protect'),
  unlockPdf(ToolCategory.pdf, '/pdf/unlock'),
  imageText(ToolCategory.text, '/text/image'),
  speech(ToolCategory.text, '/text/speech'),
  transcript(ToolCategory.text, '/text/transcript'),
  wordCounter(ToolCategory.text, '/text/counter'),
  uniqueLines(ToolCategory.text, '/text/lines'),
  sortLines(ToolCategory.text, '/text/sort'),
  fileDownload(ToolCategory.downloads, '/downloads/file'),
  videoDownload(ToolCategory.downloads, '/downloads/video'),
  password(ToolCategory.utilities, '/utilities/password'),
  color(ToolCategory.utilities, '/utilities/color'),
  dates(ToolCategory.utilities, '/utilities/dates'),
  age(ToolCategory.utilities, '/utilities/age'),
  uuid(ToolCategory.utilities, '/utilities/uuid'),
  base64(ToolCategory.utilities, '/utilities/base64'),
  url(ToolCategory.utilities, '/utilities/url'),
  json(ToolCategory.utilities, '/utilities/json'),
  deviceInfo(ToolCategory.device, '/device/info'),
  battery(ToolCategory.device, '/device/battery'),
  storage(ToolCategory.device, '/device/storage'),
  screen(ToolCategory.device, '/device/screen'),
  sensors(ToolCategory.device, '/device/sensors'),
  compass(ToolCategory.device, '/device/compass');

  const Tool(this.category, this.path);
  final ToolCategory category;
  final String path;

  /// Tools that can also work on several photos at once.
  static const batched = {compress, resize, convert};

  /// The page for several photos, for tools in [batched].
  String get batchPath => '$path/batch';
}

extension ToolCategories on ToolCategory {
  String get path => '/categories/$name';
  List<Tool> get tools => [
    for (final tool in Tool.values)
      if (tool.category == this) tool,
  ];
}

const quickTools = [Tool.compress, Tool.crop, Tool.convert];

/// Tools whose localized [words] contain every word of [query], in catalog
/// order. Case and surrounding spaces are ignored.
List<Tool> findTools(String query, List<String> Function(Tool tool) words) {
  final terms = query.toLowerCase().split(RegExp(r'\s+'))
    ..removeWhere((term) => term.isEmpty);
  if (terms.isEmpty) return const [];
  return [
    for (final tool in Tool.values)
      if (terms.every(
        (term) => words(tool).any((word) => word.toLowerCase().contains(term)),
      ))
        tool,
  ];
}
