
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../widgets/rally_background.dart';

class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key});

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  final SupabaseClient _supabase = Supabase.instance.client;

  List<Map<String, dynamic>> _workouts = [];

  Map<String, dynamic>? _weeklyGoal;

  bool _isLoading = true;
  String? _error;

  int _totalWorkouts = 0;
  int _totalMinutes = 0;
  int _activeDays = 0;

  final List<int> _weeklyActivity = List.filled(7, 0);

  List<String> _weekdays = [];

  final List<String> _weekdayNames = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  static const List<String> _cardioTypes = [
    'cycling',
    'running',
    'swimming',
    'walking',
  ];

  @override
  void initState() {
    super.initState();
    _loadProgress();
  }

  Future<void> _loadProgress() async {
    final user = _supabase.auth.currentUser;

    if (user == null) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _error = 'Please sign in to view your progress.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      // Load or create the current weekly goal.
      final weeklyGoalData = await _supabase.rpc(
        'get_or_create_current_weekly_goal',
      );

      debugPrint('Weekly Goal RPC Result: $weeklyGoalData');

      // Load complete workout details, including cardio information.
      final data = await _supabase
          .from('workout_history')
          .select(
            'exercise, activity_type, distance_km, sets, reps, weight, duration_minutes, completed_at',
          )
          .eq('user_id', user.id)
          .order('completed_at', ascending: false);

      // Test read-only access to the progress table.
      final progressTest = await _supabase
          .from('progress')
          .select('id')
          .eq('user_id', user.id)
          .limit(1);

      debugPrint(
        'Progress table connection successful. '
        'Records found: ${progressTest.length}',
      );

      if (!mounted) return;

      final workouts = List<Map<String, dynamic>>.from(data);

      _calculateProgress(workouts);

      setState(() {
        _weeklyGoal = weeklyGoalData == null
            ? null
            : Map<String, dynamic>.from(weeklyGoalData);

        _workouts = workouts;
        _isLoading = false;
        _error = null;
      });
    } catch (error) {
      debugPrint('Progress loading error: $error');

      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _error = 'Could not load progress: $error';
      });
    }
  }

  void _calculateProgress(
    List<Map<String, dynamic>> workouts,
  ) {
    _totalWorkouts = workouts.length;
    _totalMinutes = 0;
    _activeDays = 0;

    _weeklyActivity.fillRange(0, 7, 0);

    final now = DateTime.now();

    final today = DateTime(
      now.year,
      now.month,
      now.day,
    );

    // Start of the rolling 7-day period.
    final sevenDaysAgo = today.subtract(
      const Duration(days: 6),
    );

    // Generate weekday labels in chronological order.
    _weekdays = List.generate(7, (index) {
      final date = sevenDaysAgo.add(Duration(days: index));
      return _weekdayNames[date.weekday - 1];
    });

    final activeDateKeys = <String>{};

    for (final workout in workouts) {
      final duration = int.tryParse(
            workout['duration_minutes']?.toString() ?? '',
          ) ??
          0;

      _totalMinutes += duration;

      final timestamp = DateTime.tryParse(
        workout['completed_at']?.toString() ?? '',
      );

      if (timestamp == null) continue;

      final localDate = timestamp.toLocal();

      final workoutDay = DateTime(
        localDate.year,
        localDate.month,
        localDate.day,
      );

      // Ignore workouts outside the last 7 days.
      if (workoutDay.isBefore(sevenDaysAgo) ||
          workoutDay.isAfter(today)) {
        continue;
      }

      // Today always appears at index 6.
      final dayIndex = workoutDay.difference(sevenDaysAgo).inDays;

      if (dayIndex < 0 || dayIndex > 6) continue;

      _weeklyActivity[dayIndex]++;

      final dateKey =
          '${workoutDay.year}-${workoutDay.month}-${workoutDay.day}';

      activeDateKeys.add(dateKey);
    }

    _activeDays = activeDateKeys.length;
  }

  String _formatDate(dynamic value) {
    if (value == null) return 'Date unavailable';

    final date = DateTime.tryParse(value.toString());

    if (date == null) return 'Date unavailable';

    final local = date.toLocal();

    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final year = local.year;

    return '$day/$month/$year';
  }

  // IDENTIFY CARDIO ACTIVITIES.

  bool _isCardioWorkout(Map<String, dynamic> workout) {
    final type = workout['activity_type']
        ?.toString()
        .toLowerCase();

    if (type != null && _cardioTypes.contains(type)) {
      return true;
    }

    // Support older records without activity_type.
    final exercise = workout['exercise']
        ?.toString()
        .trim()
        .toLowerCase();

    return exercise != null && _cardioTypes.contains(exercise);
  }

  // ACTIVITY ICONS.

  IconData _workoutIcon(Map<String, dynamic> workout) {
    final type = (workout['activity_type'] ??
            workout['exercise'] ??
            'exercising')
        .toString()
        .trim()
        .toLowerCase();

    switch (type) {
      case 'cycling':
        return Icons.directions_bike;
      case 'running':
        return Icons.directions_run;
      case 'swimming':
        return Icons.pool;
      case 'walking':
        return Icons.directions_walk;
      default:
        return Icons.fitness_center;
    }
  }

  Widget _metricCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color color,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 12),
            Text(
              value,
              style: const TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _weeklyChart() {
    final maxValue = _weeklyActivity.fold<int>(
      0,
      (previous, current) =>
          current > previous ? current : previous,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Weekly Activity',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Your workouts over the last 7 days',
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 160,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List.generate(7, (index) {
                  final count = _weeklyActivity[index];

                  final barHeight = maxValue == 0
                      ? 0.0
                      : (count / maxValue) * 105;

                  return Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          count.toString(),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          height: barHeight == 0 ? 4 : barHeight,
                          width: 20,
                          decoration: BoxDecoration(
                            color: Colors.purple.shade400,
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _weekdays[index],
                          style: const TextStyle(fontSize: 11),
                        ),
                      ],
                    ),
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // WEEKLY GOAL CARD
  // ==========================================

  Widget _weeklyGoalCard() {
    if (_weeklyGoal == null) {
      return const SizedBox.shrink();
    }

    final target =
        (_weeklyGoal!['target_workouts'] as num?)?.toInt() ?? 3;

    final completed =
        (_weeklyGoal!['completed_workouts'] as num?)?.toInt() ?? 0;

    final remaining = (target - completed).clamp(0, target);

    final progress = target <= 0
        ? 0.0
        : (completed / target).clamp(0.0, 1.0).toDouble();

    final percentage = (progress * 100).round();

    final isCompleted = _weeklyGoal!['is_completed'] == true;

    final pink = Colors.pink.shade400;
    final purple = Colors.purple.shade400;

    String encouragement;

    if (isCompleted) {
      encouragement = 'Weekly goal completed! Amazing work! 🎉';
    } else if (completed == 0) {
      encouragement = 'Start your week strong. Every workout counts!';
    } else if (remaining == 1) {
      encouragement = 'Just one more workout to reach your goal!';
    } else {
      encouragement = '$remaining workouts left to reach your weekly goal!';
    }

    return Card(
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          gradient: LinearGradient(
            colors: [
              Colors.pink.shade50,
              Colors.purple.shade50,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Card header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: pink.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.flag_rounded,
                    color: purple,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Weekly Goal',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'Your weekly fitness challenge',
                        style: TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
                Text(
                  '$percentage%',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: purple,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 22),

            // Workout counter
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '$completed',
                  style: TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.bold,
                    color: purple,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(
                    bottom: 7,
                    left: 5,
                  ),
                  child: Text(
                    '/ $target workouts',
                    style: TextStyle(
                      fontSize: 15,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Progress bar
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 12,
                backgroundColor: pink.withOpacity(0.15),
                valueColor: AlwaysStoppedAnimation<Color>(
                  isCompleted ? pink : purple,
                ),
              ),
            ),

            const SizedBox(height: 12),

            // Encouragement text
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  isCompleted
                      ? Icons.celebration_rounded
                      : Icons.favorite_rounded,
                  color: pink,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    encouragement,
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey.shade700,
                      fontWeight: isCompleted
                          ? FontWeight.w600
                          : FontWeight.normal,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // RECENT WORKOUTS
  // ==========================================

  Widget _recentWorkouts() {
    if (_workouts.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Center(
            child: Text('No workout history available yet.'),
          ),
        ),
      );
    }

    final recent = _workouts.take(5).toList();

    return Column(
      children: recent.map((workout) {
        final isCardio = _isCardioWorkout(workout);

        final duration =
            workout['duration_minutes']?.toString() ?? '—';

        final date = _formatDate(workout['completed_at']);

        final String details;

        if (isCardio) {
          final distance = workout['distance_km'];

          details = [
            if (distance != null) 'Distance: $distance km',
            'Duration: $duration minutes',
            date,
          ].join('\n');
        } else {
          final sets = workout['sets']?.toString() ?? '—';
          final reps = workout['reps']?.toString() ?? '—';
          final weight = workout['weight'];

          details = [
            '$sets sets × $reps reps',
            if (weight != null) 'Weight: $weight kg',
            'Duration: $duration minutes',
            date,
          ].join('\n');
        }

        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            leading: CircleAvatar(
              child: Icon(_workoutIcon(workout)),
            ),
            title: Text(
              workout['exercise']?.toString() ?? 'Exercise',
              style: const TextStyle(
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Text(
              details,
              maxLines: 4,
            ),
            isThreeLine: true,
          ),
        );
      }).toList(),
    );
  }

  // ==========================================
  // MAIN SCREEN
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return RallyBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: const Text('My Progress', style: TextStyle(color: Colors.white)),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh, color: Colors.white),
              tooltip: 'Refresh progress',
              onPressed: _isLoading ? null : _loadProgress,
            ),
          ],
        ),
        body: _isLoading
            ? const Center(
                child: CircularProgressIndicator(),
              )
            : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.error_outline,
                            size: 48,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _error!,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: _loadProgress,
                            child: const Text('Try Again'),
                          ),
                        ],
                      ),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _loadProgress,
                    child: ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        const Text(
                          'Your Fitness Journey',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Track your activity and stay consistent.',
                          style: TextStyle(
                            color: const Color.fromARGB(255, 250, 246, 246),
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Summary metrics
                        GridView.count(
                          crossAxisCount: 2,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          childAspectRatio: 1.15,
                          children: [
                            _metricCard(
                              title: 'Total Workouts',
                              value: _totalWorkouts.toString(),
                              subtitle: 'All recorded workouts',
                              icon: Icons.fitness_center,
                              color: Colors.purple,
                            ),
                            _metricCard(
                              title: 'Workout Duration',
                              value: '$_totalMinutes min',
                              subtitle: 'Total recorded minutes',
                              icon: Icons.timer_outlined,
                              color: Colors.teal,
                            ),
                            _metricCard(
                              title: 'Active Days',
                              value: '$_activeDays',
                              subtitle: 'In the last 7 days',
                              icon: Icons.calendar_today,
                              color: Colors.orange,
                            ),
                            _metricCard(
                              title: 'This Week',
                              value: '${_weeklyActivity.reduce((a, b) => a + b)}',
                              subtitle: 'Recorded workouts',
                              icon: Icons.trending_up,
                              color: Colors.blue,
                            ),
                          ],
                        ),

                        const SizedBox(height: 16),

                        // Weekly Activity
                        _weeklyChart(),

                        const SizedBox(height: 16),

                        // Weekly Goal
                        _weeklyGoalCard(),

                        const SizedBox(height: 24),

                        // Recent Workouts
                        const Text(
                          'Recent Workouts',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 12),

                        _recentWorkouts(),
                      ],
                    ),
                  ),
      ),
    );
  }
}
