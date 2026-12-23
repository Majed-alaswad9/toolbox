import 'package:characters/characters.dart';
import 'package:equatable/equatable.dart';

import '../../image_convert/domain/conversion.dart';
import '../../images/domain/photo.dart';

const workflowOperation = 'image.workflow';
const workflowPackOperation = 'image.pack';

/// The most workflows kept on the device.
const workflowLimit = 50;
const workflowNameLimit = 60;

/// Longest sides and file sizes that a step accepts.
const workflowEdges = (least: 16, most: photoEdgeLimit);
const workflowKilobytes = (least: 10, most: 20000);

/// Common values, offered beside the fields.
const workflowEdgePresets = [1080, 1600, 2048];
const workflowKilobytePresets = [100, 200, 500];

/// HEIC is left out, because some devices can't write it and a shared
/// workflow must run on all of them.
const workflowFormats = [
  PhotoFormat.jpeg,
  PhotoFormat.png,
  PhotoFormat.webp,
  PhotoFormat.avif,
];

/// In the order they take effect. All of them share one encoding, so another
/// order would give the same file.
enum WorkflowStep { resize, metadata, convert, compress, zip }

/// Image steps that run together with one tap. A null value or false leaves
/// the step out.
final class Workflow extends Equatable {
  const Workflow({
    this.id = '',
    required this.name,
    this.edge,
    this.removeMetadata = false,
    this.format,
    this.kilobytes,
    this.zip = false,
  });

  /// Empty until it is saved. Never shared.
  final String id;
  final String name;

  /// The longest side in pixels.
  final int? edge;
  final bool removeMetadata;
  final PhotoFormat? format;

  /// The largest file size, in the decimal units the app shows.
  final int? kilobytes;
  final bool zip;

  int? get maxBytes => switch (kilobytes) {
    final kilobytes? => kilobytes * 1000,
    null => null,
  };

  List<WorkflowStep> get steps => [
    if (edge != null) WorkflowStep.resize,
    if (removeMetadata) WorkflowStep.metadata,
    if (format != null) WorkflowStep.convert,
    if (kilobytes != null) WorkflowStep.compress,
    if (zip) WorkflowStep.zip,
  ];

  Workflow withId(String id) => Workflow(
    id: id,
    name: name,
    edge: edge,
    removeMetadata: removeMetadata,
    format: format,
    kilobytes: kilobytes,
    zip: zip,
  );

  @override
  List<Object?> get props => [
    id,
    name,
    edge,
    removeMetadata,
    format,
    kilobytes,
    zip,
  ];
}

/// Control characters and direction overrides could disguise a shared name.
final _hidden = RegExp(
  '[\u0000-\u001f\u007f-\u009f\u202a-\u202e\u2066-\u2069]+',
);

/// A name on one line and within the limit. Empty when nothing is left.
String workflowName(String text) => text
    .replaceAll(_hidden, ' ')
    .trim()
    .characters
    .take(workflowNameLimit)
    .string
    .trim();

/// One encoding for all steps, so a photo loses quality only once. Null when
/// it already meets every step and no ZIP has to hold it.
///
/// A job with the source's own size and format that strips nothing means a
/// plain copy, unless the file is too large.
PhotoJob? workflowJob(Photo source, Workflow workflow) {
  final edge = workflow.edge ?? photoEdgeLimit;
  final drawing = source.format == PhotoFormat.svg;
  final fits = switch (workflow.maxBytes) {
    final most? => source.bytes <= most,
    null => true,
  };
  // Drawings have no pixels, so a longest side does not apply to them.
  final small = drawing || workflow.edge == null || source.size.longest <= edge;
  if (fits && small && (workflow.format ?? source.format) == source.format) {
    if (!workflow.removeMetadata && !workflow.zip) return null;
    return PhotoJob(
      operation: workflowOperation,
      size: source.size,
      format: source.format,
      quality: 100,
      stripMetadata: workflow.removeMetadata,
    );
  }
  final format = workflow.format ?? _written(source);
  return PhotoJob(
    operation: workflowOperation,
    size: conversionSize(source, format).within(edge),
    format: format,
    quality: conversionQuality,
  );
}

/// The format of a changed copy when the workflow names none. Drawings and
/// uncompressed files become PNG.
PhotoFormat _written(Photo source) => switch (source.format) {
  PhotoFormat.heif when !source.canWriteHeic => PhotoFormat.jpeg,
  PhotoFormat.svg || PhotoFormat.bmp || PhotoFormat.tiff => PhotoFormat.png,
  final format => format,
};

enum WorkflowFailure implements Exception {
  /// Not a workflow, or one with values this app does not accept.
  invalid,

  /// Written by a later version of the app.
  newer,

  /// [workflowLimit] is reached.
  full,
  read,
  storage,
}

/// The user's workflows. They stay on the device unless shared.
abstract interface class WorkflowRepository {
  /// Oldest first.
  Future<List<Workflow>> all();

  /// Adds a workflow without an id, or replaces the one with the same id.
  Future<Workflow> save(Workflow workflow);
  Future<void> remove(Workflow workflow);

  /// Reads a shared file that the user chooses, without saving it. Null when
  /// they cancel. Throws a [WorkflowFailure].
  Future<Workflow?> open();

  /// Hands the workflow to the share sheet as a JSON file.
  Future<void> share(Workflow workflow, ShareOrigin origin);
}

/// A finished image and its dimensions, which a size limit can reduce.
typedef WorkflowCopy = ({SavedPhoto file, PixelSize size});

/// Runs a workflow's [PhotoJob] for each photo. Throws a [PhotoFailure].
abstract interface class WorkflowRunner {
  /// Saves the copy, or leaves it in [folder] for [pack].
  Future<WorkflowCopy> process(
    Photo source,
    PhotoJob job, {
    int? maxBytes,
    String? folder,
    required bool Function() cancelled,
    required void Function(double fraction) saving,
  });

  /// A private folder for images on their way into a ZIP. [closeFolder]
  /// deletes it.
  Future<String> openFolder();
  Future<void> closeFolder(String folder);

  /// Saves one ZIP that holds [images] in this order.
  Future<SavedPhoto> pack(
    List<SavedPhoto> images, {
    required bool Function() cancelled,
    required void Function(double fraction) saving,
  });
  Future<void> sharePack(SavedPhoto pack, ShareOrigin origin);
}
