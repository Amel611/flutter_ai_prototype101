
import 'package:flutter/material.dart';
import '../services/social_feed_service.dart';

import '../widgets/rally_background.dart';
class CreatePostScreen extends StatefulWidget {
  const CreatePostScreen({super.key});

  @override
  State<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends State<CreatePostScreen> {
  final SocialFeedService _service = SocialFeedService();

  final _contentController = TextEditingController();
  final _titleController = TextEditingController();
  final _locationController = TextEditingController();
  final _limitController = TextEditingController();

  String _postType = 'thought';
  String? _activityType;
  DateTime? _scheduledAt;
  bool _isPublishing = false;

  final List<String> _activities = [
    'Walking',
    'Running',
    'Gym',
    'Cycling',
    'Yoga',
    'Swimming',
    'Hiking',
    'Other',
  ];

  @override
  void dispose() {
    _contentController.dispose();
    _titleController.dispose();
    _locationController.dispose();
    _limitController.dispose();
    super.dispose();
  }

  Future<void> _selectDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _scheduledAt ?? DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );

    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: _scheduledAt != null
          ? TimeOfDay.fromDateTime(_scheduledAt!)
          : TimeOfDay.now(),
    );

    if (time == null || !mounted) return;

    setState(() {
      _scheduledAt = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  Future<void> _publishPost() async {
    final content = _contentController.text.trim();

    if (content.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please write something first.')),
      );
      return;
    }

    if (_postType == 'plan') {
      if (_activityType == null || _titleController.text.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please select an activity and enter a title.'),
          ),
        );
        return;
      }

      final limitText = _limitController.text.trim();
      if (limitText.isNotEmpty &&
          (int.tryParse(limitText) == null ||
              int.parse(limitText) <= 0)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Participant limit must be a positive number.'),
          ),
        );
        return;
      }
    }

    setState(() {
      _isPublishing = true;
    });

    try {
      await _service.createPost(
        postType: _postType,
        content: content,
        activityType: _postType == 'plan' ? _activityType : null,
        activityTitle:
            _postType == 'plan' ? _titleController.text.trim() : null,
        location: _postType == 'plan' &&
                _locationController.text.trim().isNotEmpty
            ? _locationController.text.trim()
            : null,
        scheduledAt: _postType == 'plan' ? _scheduledAt : null,
        participantLimit: _postType == 'plan' &&
                _limitController.text.trim().isNotEmpty
            ? int.parse(_limitController.text.trim())
            : null,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Post published successfully!')),
      );

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not publish post: $e')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isPublishing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPlan = _postType == 'plan';

    return RallyBackground(
      child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('Create Post'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Post type selector
              const Text(
                'What would you like to share?',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),

              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: 'thought',
                    label: Text('Thought'),
                    icon: Icon(Icons.chat_bubble_outline),
                  ),
                  ButtonSegment(
                    value: 'plan',
                    label: Text('Activity Plan'),
                    icon: Icon(Icons.event_outlined),
                  ),
                ],
                selected: {_postType},
                onSelectionChanged: (selection) {
                  setState(() {
                    _postType = selection.first;
                  });
                },
              ),

              const SizedBox(height: 24),

              // Activity plan details
              if (isPlan) ...[
                TextField(
                  controller: _titleController,
                  decoration: const InputDecoration(
                    labelText: 'Activity title',
                    hintText: 'e.g. Evening walk at the park',
                    border: OutlineInputBorder(),
                  ),
                ),

                const SizedBox(height: 16),

                DropdownButtonFormField<String>(
                  initialValue: _activityType,
                  decoration: const InputDecoration(
                    labelText: 'Activity type',
                    border: OutlineInputBorder(),
                  ),
                  items: _activities.map((activity) {
                    return DropdownMenuItem(
                      value: activity,
                      child: Text(activity),
                    );
                  }).toList(),
                  onChanged: (value) {
                    setState(() {
                      _activityType = value;
                    });
                  },
                ),

                const SizedBox(height: 16),

                TextField(
                  controller: _locationController,
                  decoration: const InputDecoration(
                    labelText: 'Location (optional)',
                    prefixIcon: Icon(Icons.location_on_outlined),
                    border: OutlineInputBorder(),
                  ),
                ),

                const SizedBox(height: 16),

                OutlinedButton.icon(
                  onPressed: _selectDateTime,
                  icon: const Icon(Icons.calendar_month),
                  label: Text(
                    _scheduledAt == null
                        ? 'Schedule date and time (optional)'
                        : '${_scheduledAt!.day}/${_scheduledAt!.month}/${_scheduledAt!.year} '
                            '${TimeOfDay.fromDateTime(_scheduledAt!).format(context)}',
                  ),
                ),

                const SizedBox(height: 16),

                TextField(
                  controller: _limitController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Participant limit (optional)',
                    hintText: 'Leave empty for unlimited participants',
                    border: OutlineInputBorder(),
                  ),
                ),

                const SizedBox(height: 24),
              ],

              // Post content
              Text(
                isPlan ? 'Description' : 'Your thought',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),

              const SizedBox(height: 12),

              TextField(
                controller: _contentController,
                maxLines: 6,
                maxLength: 1000,
                decoration: InputDecoration(
                  hintText: isPlan
                      ? 'Tell people about your activity...'
                      : 'Share your thoughts, experiences or questions...',
                  border: const OutlineInputBorder(),
                  alignLabelWithHint: true,
                ),
              ),

              const SizedBox(height: 24),

              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _isPublishing ? null : _publishPost,
                  icon: _isPublishing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        )
                      : const Icon(Icons.send),
                  label: Text(
                    _isPublishing ? 'Publishing...' : 'Publish Post',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
    );
  }
}
