import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';
import 'package:sqflite/sqflite.dart';

import 'dependencies.config.dart';

@module
abstract class PlatformModule {
  DatabaseFactory get database => databaseFactory;
}

@InjectableInit(throwOnMissingDependencies: true)
GetIt configureDependencies() => GetIt.asNewInstance().init();
