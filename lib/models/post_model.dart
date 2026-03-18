import 'package:hive/hive.dart';

part 'post_model.g.dart';

@HiveType(typeId: 0)
class Post extends HiveObject {
  @HiveField(0)
  String id;

  @HiveField(1)
  String text;

  @HiveField(2)
  List<String> mediaPaths;

  @HiveField(3)
  String visibility;

  @HiveField(4)
  DateTime createdAt;

  Post({
    required this.id,
    required this.text,
    required this.mediaPaths,
    required this.visibility,
    required this.createdAt,
  });
}