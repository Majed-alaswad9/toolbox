# Development plan

## Phase 0 scope

Establish the project foundation, design system, shared local services and application shell. Deliver a working preferences screen and a debug-only component gallery. Phase 0 combines the first four roadmap items. No utility category is included.

## Ordered roadmap

| Order | Area | Status |
| --- | --- | --- |
| 1 | Project foundation | Implemented |
| 2 | Global design system | Implemented |
| 3 | Global services | Phase 0 primitives implemented |
| 4 | Application shell | Preferences and development gallery implemented |
| 5 | Image tools | Compression, resizing and conversion approved. Cropping and rotation awaiting review |
| 6 | Video tools | Planned |
| 7 | Network tools | Planned |
| 8 | PDF tools | Planned |
| 9 | Audio tools | Planned |
| 10 | File tools and authorized downloader | Planned |
| 11 | Utility tools | Planned |
| 12 | Text tools | Planned |
| 13 | Device tools | Planned |
| 14 | Production readiness | Planned |

## Phase 1 scope

Compress one photo to JPEG with adjustable quality, then compare, share and list recent copies. The second tool resizes one photo in proportion. The third converts one image between JPEG, PNG, HEIC, GIF, WebP, AVIF, SVG, BMP and TIFF. The fourth crops one photo. The fifth rotates one photo in quarter turns with fine adjustment from −45° to +45° in 0.1° steps. Batch work, flipping, background removal, watermarks and other image tools need separate approval.

The home screen follows the owner's design: categories, quick tools, search and a bottom bar. Categories and tools are added to the catalog only when they work. A **My Files** tab for every saved copy was deferred as a separate feature.

The supplied instructions define category order only. Use the detailed feature plan when available to select the next image tool. Do not infer a feature list from gallery samples.

## Delivery gate

Work on one approved feature at a time. Review architecture, reuse, dependency maintenance, licensing and device support before coding. Explain the approach and affected files. Implement the necessary layers, state transitions, cancellation where applicable, both locales and tests. Format, analyze, test and report actual validation. Update documentation and wait for approval before moving on.

Interrupted work is now cleaned up before the first job of each launch. Before release, verify that cleanup, large-file memory use and storage exhaustion on real devices. Production readiness also includes release signing, branded launcher assets, native privacy and backup settings, accessibility, profiling, dependency notices and distribution checks.
