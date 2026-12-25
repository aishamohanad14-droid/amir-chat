abstract interface class HomeRepository {
  Future<bool> checkFoundation();
}

class LocalHomeRepository implements HomeRepository {
  @override
  Future<bool> checkFoundation() async => true;
}
