import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../core/design/design.dart';
import '../core/services/file_selection.dart';
import '../features/home/domain/catalog.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/home/presentation/tools_screen.dart';
import '../features/image_compression/presentation/compression_cubit.dart';
import '../features/image_compression/presentation/compression_screen.dart';
import '../features/image_convert/presentation/convert_cubit.dart';
import '../features/image_convert/presentation/convert_screen.dart';
import '../features/image_crop/presentation/crop_cubit.dart';
import '../features/image_rotate/presentation/rotate_cubit.dart';
import '../features/image_watermark/presentation/watermark_cubit.dart';
import '../features/image_background/presentation/background_cubit.dart';
import '../features/image_crop/presentation/crop_screen.dart';
import '../features/image_rotate/presentation/rotate_screen.dart';
import '../features/image_watermark/presentation/watermark_screen.dart';
import '../features/image_background/presentation/background_screen.dart';
import '../features/image_metadata/presentation/metadata_cubit.dart';
import '../features/image_metadata/presentation/metadata_screen.dart';
import '../features/image_resize/presentation/resize_cubit.dart';
import '../features/image_resize/presentation/resize_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../features/showcase/presentation/gallery_screen.dart';
import '../l10n/l10n.dart';
import 'shell.dart';

/// Creates one Cubit per visit to a tool.
typedef ImageTools = ({
  CompressionCubit Function() compression,
  ConvertCubit Function() convert,
  RotateCubit Function() rotate,
  WatermarkCubit Function() watermark,
  BackgroundCubit Function() background,
  CropCubit Function() crop,
  ResizeCubit Function() resize,
  MetadataCubit Function() metadata,
  CompressionBatchCubit Function() compressionBatch,
  ResizeBatchCubit Function() resizeBatch,
  ConvertBatchCubit Function() convertBatch,
});

/// Tabs keep their own stacks. Tools and categories open above the tabs and
/// are pushed, so going back returns to wherever they were opened from.
GoRouter createRouter(FileSelection? galleryFiles, ImageTools images) {
  const gallery = '/gallery';
  final enabled = kDebugMode && galleryFiles != null;
  GoRoute tool(Tool tool, Widget Function() page) =>
      GoRoute(path: tool.path, builder: (_, _) => page());
  return GoRouter(
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => AppShell(shell),
        branches: [
          StatefulShellBranch(
            routes: [GoRoute(path: '/', builder: (_, _) => const HomeScreen())],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/tools', builder: (_, _) => const ToolsScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/settings',
                builder: (context, _) => SettingsScreen(
                  openGallery: enabled ? () => context.push(gallery) : null,
                ),
              ),
            ],
          ),
        ],
      ),
      for (final category in ToolCategory.values)
        GoRoute(
          path: category.path,
          builder: (_, _) => CategoryScreen(category),
        ),
      for (final entry in Tool.values)
        tool(entry, switch (entry) {
          Tool.rotate => () => BlocProvider(
            create: (_) => images.rotate()..initialize(),
            child: const RotateScreen(),
          ),
          Tool.watermark => () => BlocProvider(
            create: (_) => images.watermark()..initialize(),
            child: const WatermarkScreen(),
          ),
          Tool.background => () => BlocProvider(
            create: (_) => images.background()..initialize(),
            child: const BackgroundScreen(),
          ),
          Tool.crop => () => BlocProvider(
            create: (_) => images.crop()..initialize(),
            child: const CropScreen(),
          ),
          Tool.compress => () => BlocProvider(
            create: (_) => images.compression()..initialize(),
            child: const CompressionScreen(),
          ),
          Tool.resize => () => BlocProvider(
            create: (_) => images.resize()..initialize(),
            child: const ResizeScreen(),
          ),
          Tool.convert => () => BlocProvider(
            create: (_) => images.convert()..initialize(),
            child: const ConvertScreen(),
          ),
          Tool.metadata => () => BlocProvider(
            create: (_) => images.metadata()..initialize(),
            child: const MetadataScreen(),
          ),
        }),
      for (final entry in Tool.batched)
        GoRoute(
          path: entry.batchPath,
          builder: (_, _) => switch (entry) {
            Tool.compress => BlocProvider(
              create: (_) => images.compressionBatch()..initialize(),
              child: const CompressionBatchScreen(),
            ),
            Tool.resize => BlocProvider(
              create: (_) => images.resizeBatch()..initialize(),
              child: const ResizeBatchScreen(),
            ),
            Tool.convert => BlocProvider(
              create: (_) => images.convertBatch()..initialize(),
              child: const ConvertBatchScreen(),
            ),
            _ => throw StateError('$entry has no batch page'),
          },
        ),
      if (enabled)
        GoRoute(
          path: gallery,
          builder: (_, _) => GalleryScreen(files: galleryFiles),
        ),
    ],
    errorBuilder: (context, _) => AppScaffold(
      title: context.l10n.appName,
      body: Center(
        child: AppErrorView(
          message: context.l10n.missing,
          actionLabel: context.l10n.home,
          onRetry: () => context.go('/'),
        ),
      ),
    ),
  );
}
