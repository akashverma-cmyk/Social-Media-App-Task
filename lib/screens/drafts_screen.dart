import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/post_model.dart';
import '../services/storage_service.dart';
import 'create_post_screen.dart';

class DraftsScreen extends StatelessWidget {
  const DraftsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Drafts'),
      ),
      body: ValueListenableBuilder(
        valueListenable: StorageService.draftsBox.listenable(),
        builder: (context, Box<Post> box, _) {
          final drafts = StorageService.getAllDrafts();
          
          if (drafts.isEmpty) {
            return const Center(
              child: Text('No drafts saved'),
            );
          }

          return ListView.builder(
            itemCount: drafts.length,
            itemBuilder: (context, index) {
              final draft = drafts[index];
              
              return ListTile(
                title: Text(
                  draft.text.isEmpty ? 'No text' : draft.text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  '${draft.mediaPaths.length} media • ${draft.visibility}',
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    await draft.delete();
                    if (context.mounted) { 
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Draft deleted')),
                      );
                    }
                  },
                ),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => CreatePostScreen(draftPost: draft),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}