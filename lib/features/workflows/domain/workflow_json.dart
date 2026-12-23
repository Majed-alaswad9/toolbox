import 'dart:convert';

import 'workflow.dart';

const _type = 'toolix.workflow';
const _version = 1;

/// The largest file read as a workflow. Real ones are below 1 KB.
const workflowFileLimit = 64 * 1024;

/// The shared file. [Workflow.id] belongs to this device and is left out.
String encodeWorkflow(Workflow workflow) => const JsonEncoder.withIndent('  ')
    .convert({
      'type': _type,
      'version': _version,
      'name': workflow.name,
      'steps': [
        for (final step in workflow.steps)
          switch (step) {
            WorkflowStep.resize => {
              'tool': 'resize',
              'longestSide': workflow.edge,
            },
            WorkflowStep.metadata => {'tool': 'removeMetadata'},
            WorkflowStep.convert => {
              'tool': 'convert',
              'format': workflow.format!.name,
            },
            WorkflowStep.compress => {
              'tool': 'compress',
              'maxKilobytes': workflow.kilobytes,
            },
            WorkflowStep.zip => {'tool': 'zip'},
          },
      ],
    });

/// Reads a file that anyone may have written. Every step must be known and
/// within its limits, so nothing is left out silently. Throws a
/// [WorkflowFailure].
Workflow decodeWorkflow(String text) {
  final Object? json;
  try {
    json = jsonDecode(text);
  } on FormatException {
    throw WorkflowFailure.invalid;
  }
  if (json is! Map || json['type'] != _type) throw WorkflowFailure.invalid;
  final version = json['version'];
  if (version is! int || version < 1) throw WorkflowFailure.invalid;
  if (version > _version) throw WorkflowFailure.newer;
  final (name, steps) = (json['name'], json['steps']);
  if (name is! String || steps is! List || steps.isEmpty) {
    throw WorkflowFailure.invalid;
  }
  final cleaned = workflowName(name);
  final byTool = <String, Map<Object?, Object?>>{
    for (final step in steps)
      if (step case {'tool': final String tool}) tool: step,
  };
  const tools = {'resize', 'removeMetadata', 'convert', 'compress', 'zip'};
  if (cleaned.isEmpty ||
      byTool.length != steps.length ||
      !tools.containsAll(byTool.keys)) {
    throw WorkflowFailure.invalid;
  }
  int? number(String tool, String key, ({int least, int most}) range) {
    final step = byTool[tool];
    if (step == null) return null;
    final value = step[key];
    if (value is! int || value < range.least || value > range.most) {
      throw WorkflowFailure.invalid;
    }
    return value;
  }

  final convert = byTool['convert'];
  return Workflow(
    name: cleaned,
    edge: number('resize', 'longestSide', workflowEdges),
    removeMetadata: byTool.containsKey('removeMetadata'),
    format: convert == null
        ? null
        : workflowFormats.firstWhere(
            (format) => format.name == convert['format'],
            orElse: () => throw WorkflowFailure.invalid,
          ),
    kilobytes: number('compress', 'maxKilobytes', workflowKilobytes),
    zip: byTool.containsKey('zip'),
  );
}
