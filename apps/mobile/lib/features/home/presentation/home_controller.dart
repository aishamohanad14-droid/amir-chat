import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/home_state.dart';

final homeControllerProvider = NotifierProvider<HomeController, HomeState>(
  HomeController.new,
);

class HomeController extends Notifier<HomeState> {
  @override
  HomeState build() => const HomeState();
}
