
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'avatar_selection_screen.dart';
import '../services/avatar_service.dart';
import 'profile_screens.dart';
import 'workout_history_screen.dart';
import 'progress_screen.dart';
import 'achievements_screen.dart';
import 'wellness_ai_test_screen.dart';
import 'social_feed_screen.dart';
import '../widgets/daily_coach_card.dart';

import '../widgets/rally_background.dart';
// ==========================================
// AUTHENTICATION SCREEN
// ==========================================

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();

  final emailController = TextEditingController();
  final usernameController = TextEditingController();
  final passwordController = TextEditingController();

  bool isLogin = true;
  bool isLoading = false;
  bool obscurePassword = true;

  @override
  void dispose() {
    emailController.dispose();
    usernameController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  /// Returns true when the normalized username is not already registered.
  ///
  /// public_profiles must have a SELECT policy for anon and authenticated,
  /// because this check also runs before a new user signs in.
  Future<bool> _isUsernameAvailable(String username) async {
    final normalizedUsername = username.trim().toLowerCase();

    final existingProfiles = await Supabase.instance.client
        .from('public_profiles')
        .select('user_id')
        .eq('username', normalizedUsername)
        .limit(1);

    return existingProfiles.isEmpty;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      isLoading = true;
    });

    try {
      final supabase = Supabase.instance.client;

      final email = emailController.text.trim();
      final password = passwordController.text;
      final username = usernameController.text.trim().toLowerCase();

      if (isLogin) {
        await supabase.auth.signInWithPassword(
          email: email,
          password: password,
        );
      } else {
        // Check username availability before creating the auth account.
        // Usernames are normalized to lowercase before this check.
        final usernameAvailable =
            await _isUsernameAvailable(username);

        if (!usernameAvailable) {
          throw Exception(
            'This username is already taken. Please choose another.',
          );
        }

        // Create account and attach username metadata.
        final response = await supabase.auth.signUp(
          email: email,
          password: password,
          data: {
            'username': username,
            'display_name': username,
          },
        );

        if (!mounted) return;

        // Email confirmation may be required.
        // The database trigger creates public_profiles automatically.
        if (response.session == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Account created! Please check your email to confirm your account.',
              ),
              duration: Duration(seconds: 6),
            ),
          );

          setState(() {
            isLogin = true;
          });

          return;
        }
      }

      if (!mounted) return;

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => const WellnessHomeScreen(),
        ),
        (route) => false,
      );
    } on AuthException catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message)),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error.toString().replaceFirst('Exception: ', ''),
          ),
          duration: const Duration(seconds: 6),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,

      appBar: AppBar(
        title: const Text(
          'RALLY',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            letterSpacing: 4,
            fontSize: 22,
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.white,
      ),

      body: Stack(
        fit: StackFit.expand,
        children: [
          // ==========================================
          // RALLY GRADIENT BACKGROUND
          // ==========================================

          Image.asset(
            'lib/assets/images/rally_background.png',
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
          ),

          // ==========================================
          // LOGIN / SIGNUP CONTENT
          // ==========================================

          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 30,
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 20),

                      const Icon(
                        Icons.favorite,
                        size: 64,
                        color: Colors.white,
                      ),

                      const SizedBox(height: 16),

                      Text(
                        isLogin
                            ? 'Welcome back'
                            : 'Create your account',
                        textAlign: TextAlign.center,
                        style: Theme.of(context)
                            .textTheme.headlineSmall
                            ?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                      ),

                      const SizedBox(height: 10),

                      Text(
                        isLogin
                            ? 'Move together. Rise together.'
                            : 'Start your RALLY journey today.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.9),
                          fontSize: 14,
                        ),
                      ),

                      const SizedBox(height: 30),

                      // EMAIL
                      TextFormField(
                        controller: emailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Email',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.email_outlined),
                          filled: true,
                          fillColor: Colors.white,
                        ),
                        validator: (value) {
                          if (value == null ||
                              !value.contains('@') ||
                              !value.contains('.')) {
                            return 'Enter a valid email address';
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 16),

                      // USERNAME - SIGNUP ONLY
                      if (!isLogin) ...[
                        TextFormField(
                          controller: usernameController,
                          textCapitalization: TextCapitalization.none,
                          decoration: const InputDecoration(
                            labelText: 'Username',
                            hintText: 'e.g. amal_01',
                            prefixText: '@',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.alternate_email),
                            filled: true,
                            fillColor: Colors.white,
                          ),
                          validator: (value) {
                            if (isLogin) return null;

                            final username = value?.trim() ?? '';

                            if (username.isEmpty) {
                              return 'Please choose a username';
                            }

                            if (!RegExp(
                              r'^[a-zA-Z0-9_]{3,20}$',
                            ).hasMatch(username)) {
                              return 'Use 3-20 letters, numbers or underscores';
                            }

                            return null;
                          },
                        ),

                        const SizedBox(height: 8),

                        Text(
                          'Your username will be visible to other users in Community.',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.white.withValues(alpha: 0.9),
                          ),
                        ),

                        const SizedBox(height: 16),
                      ],

                      // PASSWORD
                      TextFormField(
                        controller: passwordController,
                        obscureText: obscurePassword,
                        decoration: InputDecoration(
                          labelText: 'Password',
                          border: const OutlineInputBorder(),
                          prefixIcon: const Icon(Icons.lock_outline),
                          filled: true,
                          fillColor: Colors.white,
                          suffixIcon: IconButton(
                            icon: Icon(
                              obscurePassword
                                  ? Icons.visibility
                                  : Icons.visibility_off,
                            ),
                            onPressed: () {
                              setState(() {
                                obscurePassword = !obscurePassword;
                              });
                            },
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.length < 6) {
                            return 'Password must be at least 6 characters';
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 24),

                      // LOGIN / CREATE ACCOUNT BUTTON
                      FilledButton(
                        onPressed: isLoading ? null : _submit,
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFF321080),
                          padding: const EdgeInsets.symmetric(
                            vertical: 16,
                          ),
                        ),
                        child: Text(
                          isLoading
                              ? 'Please wait...'
                              : isLogin
                                  ? 'Log in'
                                  : 'Create Account',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ),

                      const SizedBox(height: 8),

                      // SWITCH BETWEEN LOGIN AND SIGNUP
                      TextButton(
                        onPressed: isLoading
                            ? null
                            : () {
                                setState(() {
                                  isLogin = !isLogin;
                                });
                              },
                        child: Text(
                          isLogin
                              ? 'New here? Create an account'
                              : 'Already registered? Log in',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),

                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ==========================================
// WELLNESS AI DASHBOARD
// ==========================================

class WellnessHomeScreen extends StatefulWidget {
  const WellnessHomeScreen({super.key});

  @override
  State<WellnessHomeScreen> createState() =>
      _WellnessHomeScreenState();
}

class _WellnessHomeScreenState extends State<WellnessHomeScreen> {
  int _companionRefreshKey = 0;

  Future<void> _signOut(BuildContext context) async {
    try {
      await Supabase.instance.client.auth.signOut();

      if (!context.mounted) return;

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => const AuthScreen(),
        ),
        (route) => false,
      );
    } catch (error) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not log out: $error'),
        ),
      );
    }
  }

  void _openProfile(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const ProfileScreen(),
      ),
    );
  }

  void _openWorkoutHistory(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const WorkoutHistoryScreen(),
      ),
    );
  }

  void _openProgress(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const ProgressScreen(),
      ),
    );
  }

  void _openAchievements(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const AchievementsScreen(),
      ),
    );
  }

  void _openWellnessAITest(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const WellnessAITestScreen(),
      ),
    );
  }

  // Open Community Feed
  void _openCommunity(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const SocialFeedScreen(),
      ),
    );
  }

  // Open avatar selection and refresh companion when returning.
  Future<void> _openAvatarSelection(BuildContext context) async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => const AvatarSelectionScreen(),
      ),
    );

    if (!mounted) return;

    // Refresh the companion card after a successful selection.
    if (result == true) {
      setState(() {
        _companionRefreshKey++;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = Supabase.instance.client.auth.currentUser;

    return RallyBackground(
      child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        title: const Text('Let your adventure begin!',
         style: TextStyle(color: Colors.white),
         ),
       
        actions: [
          IconButton(
            tooltip: 'Log out',
            icon: const Icon(Icons.logout),
            onPressed: () => _signOut(context),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 12),

              const Text(
                'Welcome to Rally',
                style: TextStyle(
                  fontSize: 26,
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 8),

              Text(
                user?.email ?? 'Welcome back!',
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.white,
                ),
              ),

              const SizedBox(height: 20),

              // USER COMPANION
              _CompanionCard(
                key: ValueKey(_companionRefreshKey),
              ),

              const SizedBox(height: 28),

              const Text(
                'Your Wellness Dashboard',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 16),

              // DAILY AI COACH
              const DailyCoachCard(),

              const SizedBox(height: 20),

              // 1. MY PROFILE
              _DashboardCard(
                title: 'My Profile',
                description:
                    'Manage your personal information, health background, '
                    'fitness goals and wellness preferences.',
                icon: Icons.person_outline,
                color: Colors.purple,
                onTap: () => _openProfile(context),
              ),

              const SizedBox(height: 16),

              // 2. WORKOUT HISTORY
              _DashboardCard(
                title: 'Workout History',
                description:
                    'Record your exercises, sets, repetitions, '
                    'weights and workout duration.',
                icon: Icons.fitness_center,
                color: Colors.teal,
                onTap: () => _openWorkoutHistory(context),
              ),

              const SizedBox(height: 16),

              // 3. MY PROGRESS
              _DashboardCard(
                title: 'My Progress',
                description:
                    'Track your workout duration, weekly activity '
                    'and fitness progress through charts and statistics.',
                icon: Icons.show_chart,
                color: Colors.deepPurple,
                onTap: () => _openProgress(context),
              ),

              const SizedBox(height: 16),

              // 4. ACHIEVEMENTS & XP
              _DashboardCard(
                title: 'Achievements & XP',
                description:
                    'View your earned badges, track your XP points '
                    'and monitor your fitness level.',
                icon: Icons.emoji_events_outlined,
                color: Colors.orange,
                onTap: () => _openAchievements(context),
              ),

              const SizedBox(height: 16),

              // 5. COMMUNITY FEED
              _DashboardCard(
                title: 'Community',
                description:
                    'Share thoughts, discover activities, connect with others '
                    'and join fitness plans.',
                icon: Icons.people_outline,
                color: Colors.blue,
                onTap: () => _openCommunity(context),
              ),

              const SizedBox(height: 16),

              // 6. AVATAR SELECTION
              // TEMPORARY: AVATAR SELECTION TEST
              _DashboardCard(
                title: 'Choose Your Companion',
                description:
                    'Choose your egg and begin your companion journey.',
                icon: Icons.pets,
                color: Colors.purpleAccent,
                onTap: () => _openAvatarSelection(context),
              ),

              const SizedBox(height: 16),

              // 7. WELLNESS AI TEST
              _DashboardCard(
                title: 'Wellness AI Test',
                description:
                    'Chat with your AI wellness assistant for fitness nutrition '
                    'and personalized wellness guidance.',
                icon: Icons.smart_toy_outlined,
                color: Colors.pink,
                onTap: () => _openWellnessAITest(context),
              ),

              const SizedBox(height: 24),

              const Divider(),

              const SizedBox(height: 12),

              const Center(
                child: Text(
                  'Your wellness journey starts here.',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.white,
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

// ==========================================
// REUSABLE DASHBOARD CARD
// ==========================================

class _DashboardCard extends StatelessWidget {
  final String title;
  final String description;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _DashboardCard({
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  icon,
                  color: color,
                  size: 32,
                ),
              ),

              const SizedBox(width: 16),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 6),

                    Text(
                      description,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),

              const Icon(
                Icons.arrow_forward_ios,
                size: 16,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ==========================================
// USER COMPANION CARD
// ==========================================

class _CompanionCard extends StatefulWidget {
  const _CompanionCard({super.key});

  @override
  State<_CompanionCard> createState() => _CompanionCardState();
}

class _CompanionCardState extends State<_CompanionCard> {
  final AvatarService _avatarService = AvatarService();

  Map<String, dynamic>? avatar;
  int totalXp = 0;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadAvatar();
  }

  Future<void> _loadAvatar() async {
    try {
      final result = await _avatarService.getUserAvatar();
      final xp = await _avatarService.getTotalXp();

      if (!mounted) return;

      setState(() {
        avatar = result;
        totalXp = xp;
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
      });
    }
  }

  // ==========================================
  // AVATAR IMAGE PATHS
  // ==========================================

  /// Returns the egg image for a selected avatar.
  String _getEggImage(String type) {
    switch (type) {
      case 'dragon':
        return 'lib/assets/images/avatars/eggs/Dragon_egg.jpg';

      case 'bunny':
        return 'lib/assets/images/avatars/eggs/Bunny_egg.jpg';

      case 'penguin':
        return 'lib/assets/images/avatars/eggs/Penguin_egg.jpg';

      case 'phoenix':
        return 'lib/assets/images/avatars/eggs/Phoenix_egg.jpg';

      default:
        return '';
    }
  }

  /// Returns the evolution image for the selected avatar.
  String _getAvatarImage(String type, int stage) {
    // Stage 9 (Legendary) uses the final available image, Stage 8.
    final imageStage = stage.clamp(1, 8);

    switch (type) {
      case 'dragon':
        return 'lib/assets/images/avatars/dragon/Stage$imageStage.png';

      case 'bunny':
        return 'lib/assets/images/avatars/bunny/Stage$imageStage.png';

      case 'penguin':
        return 'lib/assets/images/avatars/penguin/Stage$imageStage.png';

      case 'phoenix':
        return 'lib/assets/images/avatars/phoenix/Stage$imageStage.png';

      default:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Center(
            child: CircularProgressIndicator(),
          ),
        ),
      );
    }

    if (avatar == null) {
      return const SizedBox.shrink();
    }

    final avatarType = avatar!['avatar_type'] as String;
    final avatarStage = (avatar!['avatar_stage'] as num).toInt();

    // At 0 XP, display the egg instead of an evolved avatar.
    final isEgg = totalXp <= 0;

    final avatarImage = isEgg
        ? _getEggImage(avatarType)
        : _getAvatarImage(avatarType, avatarStage);

    return Card(
      elevation: 2,
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            SizedBox(
              width: 100,
              height: 120,
              child: Image.asset(
                avatarImage,
                fit: BoxFit.contain,
              ),
            ),

            const SizedBox(width: 16),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isEgg ? 'Your Egg' : 'Your Companion',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 6),

                  Text(
                    avatarType[0].toUpperCase() +
                        avatarType.substring(1),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 6),

                  Text(
                    isEgg
                        ? 'Waiting to hatch'
                        : 'Evolution Stage $avatarStage',
                  ),

                  const SizedBox(height: 8),

                  Text(
                    isEgg
                        ? 'Earn XP to hatch your companion!'
                        : 'Keep earning XP to help your companion evolve!',
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
