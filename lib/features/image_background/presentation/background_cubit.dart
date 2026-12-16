import 'package:injectable/injectable.dart';

import '../../images/domain/photo.dart';
import '../../images/presentation/photo_tool_cubit.dart';
import '../domain/background.dart';

@injectable
class BackgroundCubit extends PhotoToolCubit<void> {
  BackgroundCubit(PhotoRepository repository)
    : super(repository, backgroundOperation, null);

  @override
  PhotoJob jobFor(Photo source, void settings) => backgroundJob(source);
}
