import 'dart:io';
import 'dart:typed_data';

import 'pdf_reader.dart';
import 'pdf_rewriter.dart';

/// What Reorder PDF needs to know before showing the pages. Runs
/// synchronously, so call it from another isolate. Throws
/// [PdfStructureError].
({int pages, bool signed}) inspectPdf(String path) {
  final document = PdfDocument.open(path);
  final pages = document.pages();
  if (pages.isEmpty) throw PdfStructureError.empty;
  return (pages: pages.length, signed: isSignedPdf(document));
}

/// One page of the new document: a page of the original, counted from zero,
/// and how many quarter turns clockwise to add.
typedef PageEdit = (int page, int turns);

/// The page tree of the copy, numbered apart from the original's objects,
/// whose references are never negative.
const _tree = -1;

const _outlineDepth = 64;
const _outlineItems = 100000;

/// Writes a copy of the PDF at [source] to [output] with [edits] as its
/// pages, in order, and returns the page count. Pages left out of [edits]
/// are dropped, together with anything only they used, and bookmarks that
/// led only to them. Everything else the document uses is copied with its
/// stream data unchanged into one flat page tree, so the copy keeps its
/// bookmarks, links, forms and information. Page labels are dropped because
/// they would no longer match. The copy is read back and every page compared
/// before returning. Runs synchronously, so call it from another isolate.
int reorderPdf(
  String source,
  String output,
  List<PageEdit> edits,
  void Function(double fraction) progress,
) {
  final bytes = File(source).readAsBytesSync();
  final document = PdfDocument.read(bytes);
  final inner = <int>{};
  final pages = document.pages(nodes: inner);
  if (pages.isEmpty) throw PdfStructureError.empty;
  final used = <int>{};
  if (edits.isEmpty) throw ArgumentError.value(edits, 'edits', 'Empty');
  for (final (page, turns) in edits) {
    if (page < 0 || page >= pages.length || !used.add(page)) {
      throw ArgumentError.value(page, 'page');
    }
    if (turns < 0 || turns > 3) throw ArgumentError.value(turns, 'turns');
  }
  final catalogNumber = document.catalog;
  final catalog = catalogNumber == null ? null : document.object(catalogNumber);
  if (catalogNumber == null || catalog is! PdfDict) {
    throw PdfStructureError.damaged;
  }

  // Replacements for the original's objects. A null drops the object, and
  // every reference to it becomes null.
  final overrides = <int, PdfValue?>{};
  final alias = {for (final node in inner) node: _tree};
  var spare = _tree - 1;
  final kids = <PdfValue>[];
  for (final (page, turns) in edits) {
    final node = pages[page];
    final number = node.number ?? spare--;
    overrides[number] = PdfDict({
      for (final MapEntry(:key, :value) in node.dict.entries.entries)
        if (key != 'Parent') key: value,
      'Parent': const PdfRef(_tree),
      if (turns != 0)
        'Rotate': PdfNumber.integer(
          _rotation(document.integer(node.dict['Rotate']), turns),
        ),
    });
    kids.add(PdfRef(number));
  }
  final removed = <int>{
    for (final page in pages)
      if (page.number case final number? when !overrides.containsKey(number))
        number,
  };
  for (final number in removed) {
    overrides[number] = null;
  }
  overrides[_tree] = PdfDict({
    'Type': const PdfName('Pages'),
    'Kids': PdfArray(kids),
    'Count': PdfNumber.integer(kids.length),
  });
  overrides[catalogNumber] = PdfDict({
    for (final MapEntry(:key, :value) in catalog.entries.entries)
      if (key != 'PageLabels' &&
          (key != 'OpenAction' || !_leadsTo(document, value, removed)))
        key: value,
    'Pages': const PdfRef(_tree),
  });
  if (removed.isNotEmpty) {
    _pruneOutline(document, catalog, removed, overrides);
  }

  final (:objects, :root, :info) = copyPdfObjects(
    document,
    catalogNumber,
    overrides: overrides,
    alias: alias,
    progress: progress,
  );

  writePackedPdf(
    File(output),
    version: pdfVersion(bytes),
    objects: objects,
    root: root,
    info: info,
    id: pdfId(document),
  );
  checkRewrittenPages(output, document, pages, edits);
  return edits.length;
}

/// [rotate] plus [turns] quarter turns clockwise, as a multiple of 90 from
/// 0 to 270.
int _rotation(int? rotate, int turns) =>
    ((((rotate ?? 0) / 90).round() + turns) % 4) * 90;

/// Whether [destination] is an explicit destination on one of [pages].
bool _leadsTo(PdfDocument document, PdfValue? destination, Set<int> pages) {
  var target = document.resolve(destination);
  if (target is PdfDict && target.name('S') == 'GoTo') {
    target = document.resolve(target['D']);
  }
  return target is PdfArray &&
      target.items.isNotEmpty &&
      target.items.first is PdfRef &&
      pages.contains((target.items.first as PdfRef).number);
}

/// Drops bookmarks that lead only to [removed] pages and have no bookmarks
/// left under them, points the others that led there where their first
/// remaining bookmark leads, then links and counts the rest again.
void _pruneOutline(
  PdfDocument document,
  PdfDict catalog,
  Set<int> removed,
  Map<int, PdfValue?> overrides,
) {
  final outlines = catalog['Outlines'];
  if (outlines is! PdfRef) return;
  final root = document.object(outlines.number);
  if (root is! PdfDict) return;
  final seen = {outlines.number};
  var budget = _outlineItems;

  // Rewrites [parent]'s children and returns what stays under it: the
  // numbers of its children and how many items show when it is open.
  ({List<int> children, int shown}) level(PdfDict parent, int depth) {
    final items = <(int, PdfDict)>[];
    var next = parent['First'];
    while (next is PdfRef && seen.add(next.number) && budget-- > 0) {
      final item = document.object(next.number);
      if (item is! PdfDict) break;
      items.add((next.number, item));
      next = item['Next'];
    }
    final kept = <(int, PdfDict, List<int>, int)>[];
    for (final (number, item) in items) {
      final below = depth < _outlineDepth
          ? level(item, depth + 1)
          : (children: const <int>[], shown: 0);
      final leads = item['Dest'] ?? item['A'];
      if (!_leadsTo(document, leads, removed)) {
        kept.add((number, item, below.children, below.shown));
      } else if (below.children.isNotEmpty) {
        // Leads where its first remaining bookmark leads instead.
        final first = overrides[below.children.first]! as PdfDict;
        kept.add((
          number,
          PdfDict({
            for (final MapEntry(:key, :value) in item.entries.entries)
              if (key != 'Dest' && key != 'A') key: value,
            'Dest': ?first['Dest'],
            'A': ?first['A'],
          }),
          below.children,
          below.shown,
        ));
      } else {
        overrides[number] = null;
      }
    }
    var shown = 0;
    for (final (index, (number, item, children, below)) in kept.indexed) {
      final count = document.integer(item['Count']);
      final open = count != null && count > 0;
      shown += 1 + (open ? below : 0);
      overrides[number] = _linked(
        item,
        previous: index > 0 ? kept[index - 1].$1 : null,
        next: index + 1 < kept.length ? kept[index + 1].$1 : null,
        children: children,
        count: count == null || children.isEmpty
            ? null
            : (open ? below : -below),
      );
    }
    return (children: [for (final item in kept) item.$1], shown: shown);
  }

  final top = level(root, 0);
  overrides[outlines.number] = _linked(
    root,
    children: top.children,
    count: top.children.isEmpty ? null : top.shown,
  );
}

PdfDict _linked(
  PdfDict item, {
  int? previous,
  int? next,
  required List<int> children,
  required int? count,
}) => PdfDict({
  for (final MapEntry(:key, :value) in item.entries.entries)
    if (!const {'Prev', 'Next', 'First', 'Last', 'Count'}.contains(key))
      key: value,
  'Prev': ?(previous == null ? null : PdfRef(previous)),
  'Next': ?(next == null ? null : PdfRef(next)),
  if (children.isNotEmpty) ...{
    'First': PdfRef(children.first),
    'Last': PdfRef(children.last),
  },
  'Count': ?(count == null ? null : PdfNumber.integer(count)),
});

/// Reads the copy at [path] back strictly, with its [password] if it has
/// one: it must have the edited pages in order, each with its original
/// size, crop and drawing, and the new rotation. Returns the copy.
PdfDocument checkRewrittenPages(
  String path,
  PdfDocument original,
  List<PdfPageNode> pages,
  List<PageEdit> edits, {
  String? password,
}) {
  final written = readWrittenPdf(path, password: password);
  final copied = written.pages();
  if (copied.length != edits.length) throw const FormatException('Pages');
  void same(List<double?> before, List<double?> after) {
    if (before.length != after.length) throw const FormatException('Page');
    for (var i = 0; i < before.length; i++) {
      if (before[i] != after[i]) throw const FormatException('Page');
    }
  }

  for (final (index, (page, turns)) in edits.indexed) {
    final before = pages[page].dict, after = copied[index].dict;
    for (final key in const ['MediaBox', 'CropBox']) {
      same(pdfNumbers(original, before[key]), pdfNumbers(written, after[key]));
    }
    same(
      turns == 0
          ? pdfNumbers(original, before['Rotate'])
          : [_rotation(original.integer(before['Rotate']), turns).toDouble()],
      pdfNumbers(written, after['Rotate']),
    );
    final drawn = _contents(original, before['Contents']);
    final kept = _contents(written, after['Contents']);
    if (drawn.length != kept.length) throw const FormatException('Contents');
    for (var i = 0; i < drawn.length; i++) {
      if (!_same(drawn[i], kept[i])) throw const FormatException('Contents');
    }
  }
  return written;
}

/// The still-encoded data of a page's content streams.
List<Uint8List> _contents(PdfDocument document, PdfValue? value) =>
    switch (document.resolve(value)) {
      PdfStream(:final data) => [data],
      PdfArray(:final items) => [
        for (final item in items)
          if (document.resolve(item) case PdfStream(:final data)) data,
      ],
      _ => const [],
    };

bool _same(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
