
import 'package:flutter/material.dart';
import '../services/avatar_service.dart';

import '../widgets/rally_background.dart';
class AvatarSelectionScreen extends StatefulWidget {
  const AvatarSelectionScreen({super.key});

  @override
  State<AvatarSelectionScreen> createState() =>
      _AvatarSelectionScreenState();
}

class _AvatarSelectionScreenState
    extends State<AvatarSelectionScreen> {
  final AvatarService _avatarService = AvatarService();

  String? selectedAvatar;
  String? existingAvatar;
  bool isLoading = true;
  bool isSaving = false;

  final List<Map<String, String>> avatars = [
    {
      'type': 'dragon',
      'name': 'Dragon',
      'image': 'lib/assets/images/avatars/eggs/Dragon_egg.jpg',
      'description': 'A powerful and mysterious companion',
    },
    {
      'type': 'bunny',
      'name': 'Bunny',
      'image': 'lib/assets/images/avatars/eggs/Bunny_egg.jpg',
      'description': 'A gentle and cheerful companion',
    },
    {
      'type': 'penguin',
      'name': 'Penguin',
      'image': 'lib/assets/images/avatars/eggs/Penguin_egg.jpg',
      'description': 'A cool and resilient companion',
    },
    {
      'type': 'phoenix',
      'name': 'Phoenix',
      'image': 'lib/assets/images/avatars/eggs/Phoenix_egg.jpg',
      'description': 'A fiery companion ready to rise',
    },
  ];

  @override
  void initState() {
    super.initState();
    _loadExistingAvatar();
  }

  Future<void> _loadExistingAvatar() async {
    try {
      final avatar = await _avatarService.getUserAvatar();

      if (!mounted) return;

      setState(() {
        existingAvatar = avatar?['avatar_type'] as String?;
        selectedAvatar = existingAvatar;
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not load avatar: $e')),
      );
    }
  }

  Future<void> _confirmSelection() async {
    if (selectedAvatar == null || isSaving) return;

    setState(() {
      isSaving = true;
    });

    try {
      await _avatarService.selectAvatar(selectedAvatar!);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Your companion has been selected!'),
        ),
      );

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      if (mounted) {
        setState(() {
          isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasAvatar = existingAvatar != null;

    return RallyBackground(
      child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text(
          'Choose Your Companion',
          style: TextStyle(color: Colors.white),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: isLoading
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const Text(
                      'Choose your egg',
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      hasAvatar
                          ? 'Your companion has already been chosen.'
                          : 'Your companion will grow as you level up. '
                              'Choose wisely — its evolution is a surprise!',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: const Color.fromARGB(255, 255, 255, 255),
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 24),

                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: avatars.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 14,
                        mainAxisSpacing: 14,
                        childAspectRatio: 0.72,
                      ),
                      itemBuilder: (context, index) {
                        final avatar = avatars[index];
                        final isSelected =
                            selectedAvatar == avatar['type'];

                        return GestureDetector(
                          onTap: hasAvatar
                              ? null
                              : () {
                                  setState(() {
                                    selectedAvatar = avatar['type'];
                                  });
                                },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: isSelected
                                    ? Theme.of(context)
                                        .colorScheme
                                        .primary
                                    : Colors.white,
                                width: isSelected ? 3 : 1,
                              ),
                              color: isSelected
                                  ? const Color.fromARGB(255, 255, 255, 255)
                                      
                                    
                                  : hasAvatar
                                    ? Colors.white
                                    : Theme.of(context)
                                      .colorScheme
                                      .surface,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.all(8),
                                    child: Image.asset(
                                      avatar['image']!,
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                ),
                                Text(
                                  avatar['name']!,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                  child: Text(
                                    avatar['description']!,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                if (isSelected)
                                  Icon(
                                    Icons.check_circle,
                                    color: const Color.fromARGB(164, 17, 226, 24),                                        
                                  ),
                                const SizedBox(height: 8), 
                              ],
                            ),
                          ),
                        );
                      },
                    ),

                    const SizedBox(height: 24),

                    if (!hasAvatar)
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: selectedAvatar == null || isSaving
                              ? null
                              : _confirmSelection,
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: isSaving
                                ? const SizedBox(
                                    height: 22,
                                    width: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Text(
                                    'Choose My Companion',
                                    style: TextStyle(fontSize: 16),
                                  ),
                          ),
                        ),
                      ),

                    if (hasAvatar)
                      const Padding(
                        padding: EdgeInsets.all(12),
                        child: Text(
                          'Your companion selection is permanent.',
                          textAlign: TextAlign.center, style: TextStyle(
                            color: Colors.white,)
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
