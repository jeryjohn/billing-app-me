import 'package:isar_community/isar.dart';
part 'record.g.dart';

@collection
class Record {
  Id id = Isar.autoIncrement;
  @Index(unique: true, replace: true)
  late String path;
  late String json;
  String state = 'clean';
  String? error;
  int schema = 1;
}
