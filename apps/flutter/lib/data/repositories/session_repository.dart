import 'package:flutter/foundation.dart';

import '../models/person.dart';

abstract class SessionRepository extends ChangeNotifier {
  Person? get person;
  bool get restoring;
  Future<void> restore();
  Future<void> login(String handle, String password);
  Future<void> logout();
  Future<void> expire();
  void mergePerson(Person person);
}
