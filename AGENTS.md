# Toolix engineering instructions

Build Toolix as an offline-first Flutter app for Android and iOS. Read [PROGRESS.md](PROGRESS.md) and [DEVELOPMENT_PLAN.md](DEVELOPMENT_PLAN.md) before choosing work. Phase 0 is the foundation. Image compression, resizing and format conversion follow it. Wait for explicit approval before each subsequent feature.

## Workflow

1. Inspect the current code, ownership, local versus application state, rebuild scope, duplicated state, lifecycle risks and existing shared services. Preserve unrelated work and existing UI unless a change is required.
2. Check dependency maintenance, licenses, privacy and Android/iOS support. Explain the approach, trade-offs and affected files before implementation.
3. Complete one approved feature at a time. Provide real behavior, localized loading, success, empty and error states as applicable, and appropriate tests. Never ship fake results, dead controls or placeholder tools.
4. Regenerate ARBs and Injectable registrations when applicable. Run `dart format lib test`, `flutter analyze` and `flutter test`. Build impacted platforms. Report actual results, unverified paths, decisions and limits. Cite relevant official Flutter and Dart documentation.
5. Update README, ARCHITECTURE, DEVELOPMENT_PLAN, PROGRESS, CHANGELOG, DESIGN_SYSTEM, DEPENDENCIES and these instructions as relevant. Record every completed feature in PROGRESS. Stop at the approval gate.

## Implementation

- Use feature-first presentation, domain and data boundaries. Keep business logic outside widgets. Avoid redundant layers for small features.
- Use flutter_bloc with immutable Equatable state. Choose Cubit for simple state and BLoC for complex event flows. Do not use setState. Use selectors or buildWhen to narrow rebuilds. Reserve ValueNotifier for isolated visual state.
- Derive values from one source. Prefer const, composition, small focused widgets and static children. Create expensive resources once outside build. Dispose owned controllers, notifiers, Cubits, routers, subscriptions and processing resources.
- Use GoRouter, constructor injection with GetIt and Injectable, SQLite for structured history and SharedPreferences for preferences. Keep plugin details out of domain models.
- Reuse the Material 3 design system. Keep strings in English and Arabic ARBs. Keep raw colors, typography, spacing and radii out of feature screens. Check RTL, light, dark and system modes. Keep the gallery debug-only.
- Process locally. Never alter original files or upload without explicit consent. Stream large files. Use isolates for CPU-intensive Dart work and prefer native hardware acceleration for media. Limit heavy work, provide progress and cancellation where supported, clean temporary files, handle unsupported formats and full storage, and persist successful outputs and history. Limit downloads to authorized files.
- Add every working tool to the `Tool` catalog in `lib/features/home/domain`, which places it on Home, Tools, its category and search. Never list a tool or category before it works.
- Keep video processing path-based through `LocalVideos` and the native video channel. Wait for encoder completion or cancellation before releasing the workspace. Require smaller files for compression and verify exact display dimensions for resizing. For conversions, check the output container, display dimensions and audio before saving. Rebuild and reinstall after changing native channels. Hot reload cannot update their handlers.
- Build single-photo tools on `lib/features/images`: return a `PhotoJob` from a `PhotoToolCubit` and show it with `PhotoToolView`. Pick photos through `PhotoPicker`, not image_picker directly, because that plugin re-encodes photos on iOS. Run heavy work inside `LocalFiles.withWorkspace`. Run integration tests on both platforms after changing native code. On a personal Android device use a separate QA build with both namespace and applicationId set to the same test-only identifier, verify the merged manifest and use `flutter test --no-uninstall integration_test -d <device>`. Flutter can use the namespace for cleanup even when the APK has a different applicationId.
- Build tools for several photos on `PhotoBatchCubit` and `PhotoBatchView`: one set of options, a `PhotoJob` per photo or null to skip it, and the same `LocalPhotos.process`. Keep batches at `batchLimit`. Metadata removal must stay lossless: change `metadata.dart` with a test per format and keep scan and removal on the same walk.
- `PhotoFormat` lists every readable and writable format. Detect the input from its content, because picker filenames may be absent or misleading. Route decoding and encoding through `PhotoTranscoder`. Tools that only accept JPEG, PNG and HEIC leave `anyFormat` off.
