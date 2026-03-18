import 'dart:io';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/post_model.dart';
import '../services/storage_service.dart';
import 'create_post_screen.dart';
import 'drafts_screen.dart';

class FeedScreen extends StatelessWidget {
  const FeedScreen({super.key});

  String getTimeAgo(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inDays > 365) {
      return '${(difference.inDays / 365).floor()}y';
    } else if (difference.inDays > 30) {
      return '${(difference.inDays / 30).floor()}mo';
    } else if (difference.inDays > 0) {
      return '${difference.inDays}d';
    } else if (difference.inHours > 0) {
      return '${difference.inHours}h';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes}m';
    } else {
      return 'Just now';
    }
  }

  void _likePost(BuildContext context, Post post) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Liked post!')),
    );
  }

  void _commentOnPost(BuildContext context, Post post) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add Comment'),
        content: TextField(
          decoration: const InputDecoration(hintText: 'Write a comment...'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('CANCEL'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Comment added!')),
                );
              }
            },
            child: const Text('POST'),
          ),
        ],
      ),
    );
  }

  Future<void> _deletePost(BuildContext context, Post post) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Post'),
        content: const Text('Are you sure you want to delete this post?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('CANCEL'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('DELETE'),
          ),
        ],
      ),
    );

    if (shouldDelete == true) {
      await post.delete();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Post deleted successfully')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Feed"),
        actions: [
          IconButton(
            icon: const Icon(Icons.drafts),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const DraftsScreen()),
              );
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        child: const Icon(Icons.add),
        onPressed: () async {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const CreatePostScreen()),
          );
          
          if (result == true && context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Post created successfully!')),
            );
          }
        },
      ),
      body: ValueListenableBuilder(
        valueListenable: StorageService.postsBox.listenable(),
        builder: (context, Box<Post> box, _) {
          final posts = StorageService.getAllPosts();
          
          if (posts.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.feed_outlined,
                    size: 80,
                    color: Colors.grey[400],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No posts yet',
                    style: TextStyle(
                      fontSize: 20,
                      color: Colors.grey[600],
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Tap the + button to create your first post',
                    style: TextStyle(color: Colors.grey[500]),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(8),
            itemCount: posts.length,
            itemBuilder: (context, index) {
              final post = posts[index];
              final timeAgo = getTimeAgo(post.createdAt);

              return PostCard(
                key: ValueKey(post.id),
                post: post,
                timeAgo: timeAgo,
                onLike: () => _likePost(context, post),
                onComment: () => _commentOnPost(context, post),
                onDelete: () => _deletePost(context, post),
              );
            },
          );
        },
      ),
    );
  }
}

class PostCard extends StatefulWidget {
  final Post post;
  final String timeAgo;
  final VoidCallback onLike;
  final VoidCallback onComment;
  final Future<void> Function() onDelete;

  const PostCard({
    super.key,
    required this.post,
    required this.timeAgo,
    required this.onLike,
    required this.onComment,
    required this.onDelete,
  });

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  final Map<String, VideoPlayerController> _controllers = {};
  final Map<String, bool> _isPlaying = {};
  String? _currentlyPlayingPath;

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  bool _isVideoFile(String path) {
    return path.endsWith(".mp4") ||
           path.endsWith(".mov") ||
           path.endsWith(".avi") ||
           path.endsWith(".mkv") ||
           path.endsWith(".3gp") ||
           path.endsWith(".webm");
  }

  Future<void> _initializeAndPlayVideo(String path) async {
    if (_currentlyPlayingPath == path && _isPlaying[path] == true) {
      await _controllers[path]?.pause();
      setState(() {
        _isPlaying[path] = false;
        _currentlyPlayingPath = null;
      });
      return;
    }

    if (_currentlyPlayingPath != null) {
      await _controllers[_currentlyPlayingPath]?.pause();
      _isPlaying[_currentlyPlayingPath!] = false;
    }

    if (!_controllers.containsKey(path)) {
      try {
        final controller = VideoPlayerController.file(File(path));
        await controller.initialize();
        
        if (!mounted) return;
        
        setState(() {
          _controllers[path] = controller;
        });

        controller.addListener(() {
          if (mounted && controller.value.position == controller.value.duration) {
            setState(() {
              _isPlaying[path] = false;
              if (_currentlyPlayingPath == path) {
                _currentlyPlayingPath = null;
              }
            });
          }
        });
      } catch (e) {
        debugPrint('Error initializing video: $e');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Could not play video: ${e.toString()}'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }
    }

    final controller = _controllers[path];
    if (controller != null && mounted) {
      await controller.play();
      setState(() {
        _isPlaying[path] = true;
        _currentlyPlayingPath = path;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                const CircleAvatar(
                  backgroundColor: Colors.blue,
                  child: Text('U'),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'User Name',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Icon(
                            widget.post.visibility == "Public" ? Icons.public :
                            widget.post.visibility == "Friends" ? Icons.people : Icons.lock,
                            size: 14,
                            color: Colors.grey,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            widget.post.visibility,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '• ${widget.timeAgo}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  onPressed: () {
                    for (final path in widget.post.mediaPaths) {
                      _controllers[path]?.dispose();
                      _controllers.remove(path);
                      _isPlaying.remove(path);
                    }
                    if (_currentlyPlayingPath != null && 
                        widget.post.mediaPaths.contains(_currentlyPlayingPath)) {
                      _currentlyPlayingPath = null;
                    }
                    widget.onDelete();
                  },
                ),
              ],
            ),
          ),

          if (widget.post.text.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                widget.post.text,
                style: const TextStyle(fontSize: 16),
              ),
            ),

          if (widget.post.mediaPaths.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(8),
              child: GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: widget.post.mediaPaths.length > 1 ? 2 : 1,
                  crossAxisSpacing: 4,
                  mainAxisSpacing: 4,
                  childAspectRatio: 1,
                ),
                itemCount: widget.post.mediaPaths.length,
                itemBuilder: (context, index) {
                  final path = widget.post.mediaPaths[index];
                  final isVideo = _isVideoFile(path);
                  final controller = _controllers[path];
                  final isPlaying = _isPlaying[path] ?? false;
                  final isCurrentVideo = _currentlyPlayingPath == path;

                  return GestureDetector(
                    onTap: isVideo ? () => _initializeAndPlayVideo(path) : null,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            color: Colors.black12,
                            child: _buildMediaContent(path, isVideo, controller, isPlaying, isCurrentVideo),
                          ),
                        ),

                        if (isVideo)
                          Positioned.fill(
                            child: AnimatedOpacity(
                              opacity: isPlaying && isCurrentVideo ? 0.0 : 0.7,
                              duration: const Duration(milliseconds: 300),
                              child: Container(
                                color: Colors.black26,
                                child: Center(
                                  child: Icon(
                                    isPlaying && isCurrentVideo 
                                        ? Icons.pause_circle_filled 
                                        : Icons.play_circle_filled,
                                    size: 50,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ),

                        if (isVideo && !isCurrentVideo)
                          const Positioned(
                            top: 4,
                            right: 4,
                            child: CircleAvatar(
                              radius: 12,
                              backgroundColor: Colors.blue,
                              child: Icon(
                                Icons.videocam,
                                size: 12,
                                color: Colors.white,
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),

          Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildActionButton(
                  icon: Icons.favorite_border,
                  label: 'Like',
                  onTap: widget.onLike,
                ),
                _buildActionButton(
                  icon: Icons.chat_bubble_outline,
                  label: 'Comment',
                  onTap: widget.onComment,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMediaContent(
    String path, 
    bool isVideo, 
    VideoPlayerController? controller,
    bool isPlaying,
    bool isCurrentVideo,
  ) {
    if (isVideo) {
      if (controller != null && controller.value.isInitialized && isCurrentVideo) {
        return Stack(
          children: [
            VideoPlayer(controller),
            if (!isPlaying)
              const Center(
                child: Icon(
                  Icons.play_circle_fill,
                  size: 50,
                  color: Colors.white,
                ),
              ),
          ],
        );
      } else {
        return const Center(
          child: Icon(
            Icons.play_circle_fill,
            size: 50,
            color: Colors.blue,
          ),
        );
      }
    } else {
      return Image.file(
        File(path),
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return const Center(
            child: Icon(
              Icons.broken_image,
              size: 40,
              color: Colors.grey,
            ),
          );
        },
      );
    }
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            Icon(icon, size: 20, color: Colors.grey[600]),
            const SizedBox(width: 4),
            Text(label, style: TextStyle(color: Colors.grey[600])),
          ],
        ),
      ),
    );
  }
}