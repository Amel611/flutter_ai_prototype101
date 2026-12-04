
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../widgets/rally_background.dart';
class WorkoutHistoryScreen extends StatefulWidget {
  const WorkoutHistoryScreen({super.key});

  @override
  State<WorkoutHistoryScreen> createState() =>
      _WorkoutHistoryScreenState();
}

class _WorkoutHistoryScreenState extends State<WorkoutHistoryScreen> {
  final _supabase = Supabase.instance.client;
  final _formKey = GlobalKey<FormState>();

  final _exerciseController = TextEditingController();
  final _setsController = TextEditingController();
  final _repsController = TextEditingController();
  final _weightController = TextEditingController();
  final _durationController = TextEditingController();

  List<Map<String, dynamic>> _workouts = [];

  String? _activeSessionId;
  int _sessionExerciseCount = 0;

  bool _isLoading = true;
  bool _isSaving = false;
  bool _isStartingSession = false;
  bool _isCompletingSession = false;

  @override
  void initState() {
    super.initState();
    _loadWorkouts();
  }

  @override
  void dispose() {
    _exerciseController.dispose();
    _setsController.dispose();
    _repsController.dispose();
    _weightController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  // LOAD WORKOUTS FROM SUPABASE

  Future<void> _loadWorkouts() async {
    final user = _supabase.auth.currentUser;

    if (user == null) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
      return;
    }

    try {
      final data = await _supabase
          .from('workout_history')
          .select()
          .eq('user_id', user.id)
          .order('completed_at', ascending: false);

      if (!mounted) return;

      setState(() {
        _workouts = List<Map<String, dynamic>>.from(data);
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      _showMessage('Could not load workouts: $error');
    }
  }

  // START A WORKOUT SESSION

  Future<void> _startSession() async {
    final user = _supabase.auth.currentUser;

    debugPrint('User ID: ${_supabase.auth.currentUser?.id}');
    debugPrint('Session exists: ${_supabase.auth.currentSession != null}');

    if (user == null) {
      _showMessage('Please sign in before starting a workout.');
      return;
    }

    setState(() {
      _isStartingSession = true;
    });

    try {
      final session = await _supabase
          .from('workout_sessions')
          .insert({
            'user_id': user.id,
            'status': 'in_progress',
          })
          .select('id')
          .single();

      if (!mounted) return;

      setState(() {
        _activeSessionId = session['id'].toString();
        _sessionExerciseCount = 0;
      });

      _showMessage('Workout session started!');
    } catch (error) {
      if (!mounted) return;
      _showMessage('Could not start workout: $error');
    } finally {
      if (mounted) {
        setState(() {
          _isStartingSession = false;
        });
      }
    }
  }

  // SAVE AN EXERCISE TO THE CURRENT SESSION

  Future<void> _saveWorkout() async {
    if (!_formKey.currentState!.validate()) return;

    final user = _supabase.auth.currentUser;
    final sessionId = _activeSessionId;

    if (user == null) {
      _showMessage('Please sign in before saving a workout.');
      return;
    }

    if (sessionId == null) {
      _showMessage('Start a workout session first.');
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final completedAt = DateTime.now().toUtc();

      await _supabase.from('workout_history').insert({
        'user_id': user.id,
        'session_id': sessionId,
        'exercise': _exerciseController.text.trim(),
        'sets': int.parse(_setsController.text.trim()),
        'reps': int.parse(_repsController.text.trim()),
        'weight': int.parse(_weightController.text.trim()),
        'duration_minutes': int.parse(_durationController.text.trim()),
        'completed_at': completedAt.toIso8601String(),
      });

      _exerciseController.clear();
      _setsController.clear();
      _repsController.clear();
      _weightController.clear();
      _durationController.clear();

      if (!mounted) return;

      setState(() {
        _sessionExerciseCount++;
      });

      await _loadWorkouts();

      if (!mounted) return;

      _showMessage('Exercise added to workout session!');
    } catch (error) {
      if (!mounted) return;

      _showMessage('Could not save exercise: $error');
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  // COMPLETE THE CURRENT SESSION

  Future<void> _completeSession() async {
    final user = _supabase.auth.currentUser;
    final sessionId = _activeSessionId;

    if (user == null || sessionId == null) {
      _showMessage('No active workout session.');
      return;
    }

    if (_sessionExerciseCount == 0) {
      _showMessage('Add at least one exercise before completing.');
      return;
    }

    setState(() {
      _isCompletingSession = true;
    });

    try {
      await _supabase
          .from('workout_sessions')
          .update({
            'status': 'completed',
            'completed_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', sessionId)
          .eq('user_id', user.id);

      if (!mounted) return;

      setState(() {
        _activeSessionId = null;
        _sessionExerciseCount = 0;
      });

      await _loadWorkouts();

      if (!mounted) return;

      _showMessage('Workout completed! You earned 50 XP 🎉');
    } catch (error) {
      if (!mounted) return;

      _showMessage('Could not complete workout: $error');
    } finally {
      if (mounted) {
        setState(() {
          _isCompletingSession = false;
        });
      }
    }
  }

  // FORMAT COMPLETION DATE AND TIME

  String _formatCompletedAt(dynamic value) {
    if (value == null) {
      return 'Date unavailable';
    }

    DateTime? completedAt;

    if (value is DateTime) {
      completedAt = value;
    } else {
      final dateString = value.toString().trim();

      completedAt = DateTime.tryParse(dateString);

      if (completedAt == null &&
          dateString.contains(' ') &&
          !dateString.contains('T')) {
        completedAt = DateTime.tryParse(
          dateString.replaceFirst(' ', 'T'),
        );
      }
    }

    if (completedAt == null) {
      return 'Date unavailable';
    }

    final localDate = completedAt.toLocal();

    final day = localDate.day.toString().padLeft(2, '0');
    final month = localDate.month.toString().padLeft(2, '0');
    final year = localDate.year;

    final hour = localDate.hour % 12 == 0
        ? 12
        : localDate.hour % 12;

    final minute = localDate.minute.toString().padLeft(2, '0');

    final period = localDate.hour >= 12 ? 'PM' : 'AM';

    return "$day/$month/$year • $hour:$minute $period";
  }

  // SHOW MESSAGES

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // NUMBER INPUT FIELD

  Widget _numberField(
    TextEditingController controller,
    String label,
  ) {
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      validator: (value) {
        if (value == null || value.trim().isEmpty) {
          return 'Enter $label';
        }

        final number = int.tryParse(value.trim());

        if (number == null || number < 0) {
          return 'Enter a valid whole number';
        }

        return null;
      },
    );
  }

  // WORKOUT CARD

  Widget _workoutCard(Map<String, dynamic> workout) {
    final dateLabel = _formatCompletedAt(workout['completed_at']);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: const CircleAvatar(
          child: Icon(Icons.fitness_center),
        ),
        title: Text(
          workout['exercise']?.toString() ?? 'Exercise',
          style: const TextStyle(
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          '${workout['sets']} sets × ${workout['reps']} reps'
          '\nWeight: ${workout['weight']} kg'
          ' • Duration: ${workout['duration_minutes']} min'
          '\nCompleted: $dateLabel',
        ),
        isThreeLine: true,
      ),
    );
  }

  // ACTIVE SESSION CARD

  Widget _activeSessionCard() {
    return Card(
      color: Theme.of(context).colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                Icon(Icons.timer),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Workout In Progress',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 8),

            Text(
              'Exercises added: $_sessionExerciseCount',
            ),

            const SizedBox(height: 12),

            FilledButton.icon(
              onPressed: _isCompletingSession || _isSaving
                  ? null
                  : _completeSession,
              icon: const Icon(Icons.check_circle),
              label: Padding(
                padding: const EdgeInsets.all(8),
                child: Text(
                  _isCompletingSession
                      ? 'Completing...'
                      : 'Complete Workout (+50 XP)',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // MAIN SCREEN

  @override
  Widget build(BuildContext context) {
    final hasActiveSession = _activeSessionId != null;

    return RallyBackground(
      child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text(
          'Workout History',
          style: TextStyle(color: Colors.white),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _loadWorkouts,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // SESSION START / ACTIVE SESSION

            if (!hasActiveSession)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Workout Session',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 8),

                      const Text(
                        'Start a workout session before recording '
                        'your exercises. Complete it when you finish '
                        'to earn XP.',
                      ),

                      const SizedBox(height: 16),

                      FilledButton.icon(
                        onPressed: _isStartingSession
                            ? null
                            : _startSession,
                        icon: const Icon(Icons.play_arrow),
                        label: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Text(
                            _isStartingSession
                                ? 'Starting...'
                                : 'Start Workout',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              _activeSessionCard(),

            const SizedBox(height: 16),

            // RECORD EXERCISE FORM

            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Record an Exercise',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 16),

                      TextFormField(
                        controller: _exerciseController,
                        enabled: hasActiveSession && !_isSaving,
                        decoration: const InputDecoration(
                          labelText: 'Exercise',
                          hintText: 'e.g. Squats',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          if (value == null ||
                              value.trim().isEmpty) {
                            return 'Enter an exercise name';
                          }

                          return null;
                        },
                      ),

                      const SizedBox(height: 12),

                      _numberField(_setsController, 'Sets'),

                      const SizedBox(height: 12),

                      _numberField(_repsController, 'Reps'),

                      const SizedBox(height: 12),

                      _numberField(
                        _weightController,
                        'Weight Used (kg)',
                      ),

                      const SizedBox(height: 12),

                      _numberField(
                        _durationController,
                        'Duration (minutes)',
                      ),

                      const SizedBox(height: 16),

                      FilledButton(
                        onPressed: !hasActiveSession || _isSaving
                            ? null
                            : _saveWorkout,
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Text(
                            _isSaving
                                ? 'Saving...'
                                : 'Add Exercise to Session',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 24),

            // PREVIOUS WORKOUTS

            const Text(
              'Previous Exercises',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),

            const SizedBox(height: 12),

            if (_isLoading)
              const Center(
                child: CircularProgressIndicator(),
              )
            else if (_workouts.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text('No workouts recorded yet.'),
                ),
              )
            else
              ..._workouts.map(_workoutCard),
          ],
        ),
      ),
    ),
    );
  }
}
