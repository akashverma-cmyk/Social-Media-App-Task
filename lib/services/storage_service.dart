import 'package:hive/hive.dart';
import '../models/post_model.dart';

class StorageService {
  static const String _postsBoxName = 'posts';
  static const String _draftsBoxName = 'drafts';
  
  static late Box<Post> _postsBox;
  static late Box<Post> _draftsBox;
  
  static Future<void> init() async {
    _postsBox = await Hive.openBox<Post>(_postsBoxName);
    _draftsBox = await Hive.openBox<Post>(_draftsBoxName);
  }
  
  static Box<Post> get postsBox => _postsBox;
  static Box<Post> get draftsBox => _draftsBox;
  
  static Future<void> addPost(Post post) async {
    await _postsBox.add(post);
  }
  
  static Future<void> saveDraft(Post draft) async {
    await _draftsBox.add(draft);
  }
  
  static Future<void> deleteDraft(String id) async {
    final draft = _draftsBox.values.firstWhere(
      (post) => post.id == id,
      orElse: () => throw Exception('Draft not found'),
    );
    await draft.delete();
  }
  
  static List<Post> getAllPosts() {
    return _postsBox.values.toList().reversed.toList(); 
  }
  
  static List<Post> getAllDrafts() {
    return _draftsBox.values.toList().reversed.toList();
  }
}