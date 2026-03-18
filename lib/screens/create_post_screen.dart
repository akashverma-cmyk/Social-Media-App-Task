import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';
import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';
import '../models/post_model.dart';
import '../services/storage_service.dart';

class CreatePostScreen extends StatefulWidget {
  final Post? draftPost;
  
  const CreatePostScreen({super.key, this.draftPost});

  @override
  State<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends State<CreatePostScreen> with SingleTickerProviderStateMixin {
  late TextEditingController _controller;
  final List<XFile> _media = [];
  String _visibility = "Public";
  bool _showEmojiPicker = false;
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  
  final List<String> _hashtagSuggestions = ['#flutter', '#dart', '#coding', '#socialmedia', '#appdev'];
  final List<String> _mentionSuggestions = ['@john', '@jane', '@devteam', '@designer'];
  
  bool _showSuggestions = false;
  String _currentInput = '';

  final picker = ImagePicker();
  final uuid = Uuid();

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
    
    if (widget.draftPost != null) {
      _controller.text = widget.draftPost!.text;
      _media.addAll(widget.draftPost!.mediaPaths.map((path) => XFile(path)));
      _visibility = widget.draftPost!.visibility;
    }
    
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeIn),
    );
    
    _controller.addListener(_onTextChanged);
  }

  void _onTextChanged() {
    setState(() {
      _currentInput = _controller.text;
      _showSuggestions = _currentInput.contains('#') || _currentInput.contains('@');
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _pickMedia() async {
    try {
      final List<XFile>? files = await picker.pickMultiImage();

      if (files == null || files.isEmpty) return;

      if (!mounted) return;

      setState(() {
        _media.addAll(files);
      });

      _animationController.reset();
      _animationController.forward();

    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to pick images'),
          backgroundColor: Colors.red,
        ),
      );

      debugPrint("Image Picker Error: $e");
    }
  }

  Future<void> _pickVideo() async {
    try {
      final XFile? file = await picker.pickVideo(source: ImageSource.gallery);
      if (file != null) {
        if (mounted) {
          setState(() {
            _media.add(file);
            _animationController.forward(from: 0.0);
          });
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error picking video: $e')),
        );
      }
    }
  }

  void _removeMedia(int index) {
    setState(() {
      _media.removeAt(index);
      if (_media.isEmpty) {
        _animationController.reverse();
      }
    });
  }

  void _savePost() async {
    final post = Post(
      id: uuid.v4(),
      text: _controller.text,
      mediaPaths: _media.map((e) => e.path).toList(),
      visibility: _visibility,
      createdAt: DateTime.now(),
    );

    await StorageService.addPost(post);
    
    if (widget.draftPost != null) {
      await StorageService.deleteDraft(widget.draftPost!.id);
    }
    
    if (mounted) {
      Navigator.pop(context, true);
    }
  }

  void _saveAsDraft() async {
    if (_controller.text.isEmpty && _media.isEmpty) return;
    
    final draft = Post(
      id: uuid.v4(),
      text: _controller.text,
      mediaPaths: _media.map((e) => e.path).toList(),
      visibility: _visibility,
      createdAt: DateTime.now(),
    );

    await StorageService.saveDraft(draft);
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Draft saved!')),
      );
      Navigator.pop(context);
    }
  }

  void _insertSuggestion(String suggestion) {
    final text = _controller.text;
    final cursorPos = _controller.selection.base.offset;
    
    if (cursorPos >= 0) {
      final lastAt = text.lastIndexOf('@', cursorPos - 1);
      final lastHash = text.lastIndexOf('#', cursorPos - 1);
      final lastSpecial = lastAt > lastHash ? lastAt : lastHash;
      
      if (lastSpecial >= 0) {
        final newText = '${text.substring(0, lastSpecial)}$suggestion ${text.substring(cursorPos)}';
        _controller.text = newText;
        _controller.selection = TextSelection.collapsed(
          offset: lastSpecial + suggestion.length + 1,
        );
      }
    }
  }

  Future<bool> _onWillPop() async {
    if (_controller.text.isNotEmpty || _media.isNotEmpty) {
      final shouldDiscard = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Discard post?'),
          content: const Text('You have unsaved changes. Do you want to discard this post?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('KEEP EDITING'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('DISCARD'),
            ),
          ],
        ),
      );
      return shouldDiscard ?? false;
    }
    return true;
  }

  Future<void> _handleBackNavigation() async {
    if (_controller.text.isNotEmpty || _media.isNotEmpty) {
      final shouldDiscard = await _onWillPop();
      if (shouldDiscard && mounted) {
        Navigator.pop(context);
      }
    } else {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isPostEnabled = _controller.text.isNotEmpty || _media.isNotEmpty;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) {
          return;
        }
        _handleBackNavigation();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text("Create Post"),
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: _handleBackNavigation,
          ),
          actions: [
            TextButton(
              onPressed: isPostEnabled ? _savePost : null,
              style: TextButton.styleFrom(
                foregroundColor: isPostEnabled ? Colors.blue : Colors.grey,
              ),
              child: const Text("Post"),
            ),
          ],
        ),
        body: GestureDetector(
          onTap: () => FocusScope.of(context).unfocus(),
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const CircleAvatar(
                            backgroundColor: Colors.blue,
                            child: Text('U'),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: _controller,
                              maxLines: null,
                              decoration: const InputDecoration(
                                hintText: "What's on your mind?",
                                border: InputBorder.none,
                              ),
                            ),
                          ),
                        ],
                      ),
                      
                      if (_showSuggestions) ...[
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 50,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            children: [
                              ..._hashtagSuggestions.map((tag) => 
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ActionChip(
                                    label: Text(tag),
                                    onPressed: () => _insertSuggestion(tag),
                                  ),
                                ),
                              ),
                              ..._mentionSuggestions.map((mention) => 
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ActionChip(
                                    label: Text(mention),
                                    onPressed: () => _insertSuggestion(mention),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      
                      const SizedBox(height: 16),
                      
                      if (_media.isNotEmpty)
                        FadeTransition(
                          opacity: _fadeAnimation,
                          child: SizedBox(
                            height: 200,
                            child: ListView.builder(
                              scrollDirection: Axis.horizontal,
                              itemCount: _media.length,
                              itemBuilder: (context, index) {
                                final file = _media[index];
                                final path = file.path;
                                
                                final isVideo = path.endsWith(".mp4") ||
                                                path.endsWith(".mov") ||
                                                path.endsWith(".avi") ||
                                                path.endsWith(".mkv") ||
                                                path.endsWith(".3gp") ||
                                                path.endsWith(".webm");

                                return Stack(
                                  children: [
                                    Container(
                                      margin: const EdgeInsets.only(right: 8),
                                      width: 150,
                                      height: 200,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(8),
                                        color: Colors.black12,
                                      ),
                                      child: isVideo
                                          ? const Center(
                                              child: Icon(
                                                Icons.play_circle_fill,
                                                size: 50,
                                                color: Colors.blue,
                                              ),
                                            )
                                          : ClipRRect(
                                              borderRadius: BorderRadius.circular(8),
                                              child: Image.file(
                                                File(path),
                                                fit: BoxFit.cover,
                                                errorBuilder: (context, error, stackTrace) {
                                                  return Container(
                                                    color: Colors.grey[300],
                                                    child: const Center(
                                                      child: Icon(
                                                        Icons.broken_image,
                                                        size: 50,
                                                        color: Colors.grey,
                                                      ),
                                                    ),
                                                  );
                                                },
                                              ),
                                            ),
                                    ),
                                    Positioned(
                                      top: 4,
                                      right: 12,
                                      child: CircleAvatar(
                                        radius: 12,
                                        backgroundColor: Colors.black54,
                                        child: IconButton(
                                          padding: EdgeInsets.zero,
                                          icon: const Icon(
                                            Icons.close,
                                            size: 16,
                                            color: Colors.white,
                                          ),
                                          onPressed: () => _removeMedia(index),
                                        ),
                                      ),
                                    ),
                                    if (isVideo)
                                      const Positioned(
                                        bottom: 4,
                                        left: 12,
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
                                );
                              },
                            ),
                          ),
                        ),
                      
                      const SizedBox(height: 16),
                      
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _pickMedia,
                              icon: const Icon(Icons.photo_library),
                              label: const Text("Add Images"),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _pickVideo,
                              icon: const Icon(Icons.video_library),
                              label: const Text("Add Video"),
                            ),
                          ),
                        ],
                      ),
                      
                      const SizedBox(height: 16),
                      
                      Align(
                        alignment: Alignment.centerLeft,
                        child: IconButton(
                          icon: Icon(_showEmojiPicker ? Icons.keyboard : Icons.emoji_emotions),
                          onPressed: () {
                            setState(() {
                              _showEmojiPicker = !_showEmojiPicker;
                            });
                          },
                        ),
                      ),
                      
                      Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: DropdownButton<String>(
                          value: _visibility,
                          isExpanded: true,
                          underline: const SizedBox(),
                          items: ["Public", "Friends", "Only Me"]
                              .map((e) => DropdownMenuItem(
                                    value: e,
                                    child: Row(
                                      children: [
                                        Icon(
                                          e == "Public" ? Icons.public :
                                          e == "Friends" ? Icons.people : Icons.lock,
                                          size: 18,
                                        ),
                                        const SizedBox(width: 8),
                                        Text(e),
                                      ],
                                    ),
                                  ))
                              .toList(),
                          onChanged: (val) {
                            setState(() {
                              _visibility = val!;
                            });
                          },
                        ),
                      ),
                      
                      const SizedBox(height: 16),
                      
                      if (_controller.text.isNotEmpty || _media.isNotEmpty)
                        OutlinedButton.icon(
                          onPressed: _saveAsDraft,
                          icon: const Icon(Icons.save),
                          label: const Text("Save as Draft"),
                        ),
                    ],
                  ),
                ),
              ),
              
              if (_showEmojiPicker)
                SizedBox(
                  height: 250,
                  child: EmojiPicker(
                    onEmojiSelected: (category, emoji) {
                      if (mounted) {
                        setState(() {
                          _controller.text += emoji.emoji;
                        });
                      }
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}