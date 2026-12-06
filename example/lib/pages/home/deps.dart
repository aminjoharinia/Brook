import 'package:fluxy/fluxy.dart';

import 'data/home_api_provider.dart';
import 'data/home_repository.dart';
import 'domain/adapters/repository_adapter.dart';
import 'presentation/controllers/details_controller.dart';
import 'presentation/controllers/home_controller.dart';

// Every dependency is a top-level Dep. App-wide ones are built on first
// use and kept; page-owned ones are registered by their page's Binding and
// closed with the page. Tests swap any of them with overrideWith.

final homeProvider = Dep<IHomeProvider>(() => HomeProvider());

final homeRepository = Dep<IHomeRepository>(
  () => HomeRepository(provider: homeProvider()),
);

final homeController = Dep(
  () => HomeController(homeRepository: homeRepository()),
);

final detailsController = Dep(
  () => DetailsController(homeRepository: homeRepository()),
);
