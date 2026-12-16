import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../core/design/design.dart';
import '../core/services/file_selection.dart';
import '../features/image_compression/presentation/compression_cubit.dart';
import '../features/image_compression/presentation/compression_screen.dart';
import '../features/image_convert/presentation/convert_cubit.dart';
import '../features/image_convert/presentation/convert_screen.dart';
import '../features/image_resize/presentation/resize_cubit.dart';
import '../features/image_resize/presentation/resize_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../features/showcase/presentation/gallery_screen.dart';
import '../l10n/l10n.dart';

/// Creates one Cubit per visit to a tool.
typedef ImageTools = ({
  CompressionCubit Function() compression,
  ConvertCubit Function() convert,
  ResizeCubit Function() resize,
});

GoRouter createRouter(FileSelection? galleryFiles, ImageTools images) {
  const gallery = 'gallery';
  const compression = 'images/compress';
  const resize = 'images/resize';
  const convert = 'images/convert';
  final enabled = kDebugMode && galleryFiles != null;
  return GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, _) => SettingsScreen(
          openCompression: () => context.go('/$compression'),
          openResize: () => context.go('/$resize'),
          openConvert: () => context.go('/$convert'),
          openGallery: enabled ? () => context.go('/$gallery') : null,
        ),
        routes: [
          GoRoute(
            path: compression,
            builder: (_, _) => BlocProvider(
              create: (_) => images.compression()..initialize(),
              child: const CompressionScreen(),
            ),
          ),
          GoRoute(
            path: resize,
            builder: (_, _) => BlocProvider(
              create: (_) => images.resize()..initialize(),
              child: const ResizeScreen(),
            ),
          ),
          GoRoute(
            path: convert,
            builder: (_, _) => BlocProvider(
              create: (_) => images.convert()..initialize(),
              child: const ConvertScreen(),
            ),
          ),
          if (enabled)
            GoRoute(
              path: gallery,
              builder: (_, _) => GalleryScreen(files: galleryFiles),
            ),
        ],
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
