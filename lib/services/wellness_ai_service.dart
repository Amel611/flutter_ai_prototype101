
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class WellnessAIService {
  final SupabaseClient _supabase = Supabase.instance.client;

  Future<String> sendMessage(
    String message, {
    List<Map<String, String>> history = const [],
  }) async {
    final response = await _supabase.functions.invoke(
      'wellness-assistant',
      body: {
        'message': message,
        'history': history,
      },
    );

    if (response.status != 200) {
      throw Exception('AI request failed: ${response.data}');
    }

    final data = response.data;

    if (data == null || data['reply'] == null) {
      throw Exception('The AI returned an empty response.');
    }

    return data['reply'] as String;
  }

  // Extract the actual focus section to avoid detecting incidental
  // mentions of mobility/cardio/etc. elsewhere in the plan.
  String _extractFocusSection(String planContent) {
    final headings = [
      "Today's Focus",
      "Today’s Focus",
      "Today's focus",
      "Today’s focus",
    ];

    for (final heading in headings) {
      final start = planContent.toLowerCase().indexOf(
            heading.toLowerCase(),
          );

      if (start != -1) {
        final remaining = planContent.substring(start);

        final nextHeading = RegExp(
          r'\n\s*#{1,6}\s+',
        ).firstMatch(
          remaining.substring(
            remaining.indexOf('\n') + 1,
          ),
        );

        if (nextHeading != null) {
          return remaining.substring(
            0,
            remaining.indexOf('\n') + 1 + nextHeading.start,
          );
        }

        return remaining.substring(
          0,
          remaining.length > 500 ? 500 : remaining.length,
        );
      }
    }

    return planContent.length > 500
        ? planContent.substring(0, 500)
        : planContent;
  }

  // Identify the focus of a previous plan.
  String _detectLastFocus(String planContent) {
    final focusText = _extractFocusSection(planContent);
    final text = focusText.toLowerCase();

    if (text.contains('mobility') ||
        text.contains('flexibility') ||
        text.contains('stretching')) {
      return 'mobility';
    }

    if (text.contains('upper body') ||
        text.contains('upper-body') ||
        text.contains('shoulder press') ||
        text.contains('push-up') ||
        text.contains('push up')) {
      return 'upper_body';
    }

    if (text.contains('lower body') ||
        text.contains('lower-body') ||
        text.contains('squat') ||
        text.contains('lunge') ||
        text.contains('glute')) {
      return 'lower_body';
    }

    if (text.contains('full body') ||
        text.contains('full-body') ||
        text.contains('full body strength')) {
      return 'full_body_strength';
    }

    if (text.contains('cardio') ||
        text.contains('brisk walk') ||
        text.contains('cycling') ||
        text.contains('running') ||
        text.contains('endurance')) {
      return 'cardio';
    }

    if (text.contains('core') ||
        text.contains('dead bug') ||
        text.contains('plank')) {
      return 'core';
    }

    if (text.contains('functional training') ||
        text.contains('functional workout')) {
      return 'functional';
    }

    if (text.contains('active recovery') ||
        text.contains('recovery day') ||
        text.contains('rest day')) {
      return 'recovery';
    }

    return 'unknown';
  }

  // Select a preferred focus different from the latest plan.
  String _selectWorkoutFocus(List<dynamic> recentPlans) {
    if (recentPlans.isEmpty) {
      return 'full_body_strength';
    }

    final latestPlan =
        (recentPlans.first['plan_content'] ?? '').toString();

    final lastFocus = _detectLastFocus(latestPlan);

    switch (lastFocus) {
      case 'cardio':
        return 'upper_body';

      case 'full_body_strength':
        return 'mobility';

      case 'upper_body':
        return 'lower_body';

      case 'lower_body':
        return 'upper_body';

      case 'core':
        return 'cardio';

      case 'mobility':
        return 'full_body_strength';

      case 'functional':
        return 'cardio';

      case 'recovery':
        return 'full_body_strength';

      default:
        return 'full_body_strength';
    }
  }

  // Keep recent AI-plan context from becoming excessively large.
  String _trimPlan(
    String plan, {
    int maxCharacters = 1000,
  }) {
    if (plan.length <= maxCharacters) return plan;

    return "${plan.substring(0, maxCharacters)}\n[Plan shortened for context]";
  }

  // Format the user's selected activity preferences.
  String _formatPreferredActivities(dynamic activities) {
    if (activities is! List || activities.isEmpty) {
      return 'The user has not selected activity preferences yet. '
          'Recommend suitable activities based on their profile and goals.';
    }

    return activities
        .map((activity) => activity.toString())
        .join(', ');
  }

  // Build context using the actual activity type.
  String _formatWorkoutContext(List<dynamic> workouts) {
    if (workouts.isEmpty) {
      return 'No completed workouts have been recorded.';
    }

    return workouts.map((workout) {
      final activityType =
          (workout['activity_type'] ?? 'exercising').toString();

      final duration = workout['duration_minutes'] ?? 'Not recorded';
      final completedAt = workout['completed_at'] ?? 'Unknown date';

      if (activityType == 'cycling' ||
          activityType == 'running' ||
          activityType == 'swimming' ||
          activityType == 'walking') {
        return '''
Activity: ${activityType.toUpperCase()}
Distance: ${workout['distance_km'] ?? 'Not recorded'} km
Duration: $duration minutes
Completed: $completedAt
''';
      }

      return '''
Activity type: Exercising
Exercise: ${workout['exercise'] ?? 'Not recorded'}
Sets: ${workout['sets'] ?? 'Not recorded'}
Reps: ${workout['reps'] ?? 'Not recorded'}
Weight: ${workout['weight'] ?? 'Not recorded'} kg
Duration: $duration minutes
Completed: $completedAt
''';
    }).join('\n---\n');
  }

  Future<String> getDailyCoachRecommendation({
    bool forceRefresh = false,
  }) async {
    final user = _supabase.auth.currentUser;

    if (user == null) {
      throw Exception('You must be logged in to generate a daily plan.');
    }

    // Get today's local date.
    final now = DateTime.now();
    final today =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    // Check whether today's plan already exists.
    if (!forceRefresh) {
      final savedPlan = await _supabase
          .from('daily_plans')
          .select('plan_content')
          .eq('user_id', user.id)
          .eq('plan_date', today)
          .maybeSingle();

      if (savedPlan != null) {
        return savedPlan['plan_content'] as String;
      }
    }

    // Retrieve the user's profile and activity preferences.
    final profile = await _supabase
        .from('profiles')
        .select('preferred_activities, fitness_level, goal_type')
        .eq('id', user.id)
        .maybeSingle();

    final preferredActivities = profile?['preferred_activities'];

    final preferredActivityContext =
        _formatPreferredActivities(preferredActivities);

    final fitnessLevel =
        profile?['fitness_level'] ?? 'Not specified';

    final fitnessGoal =
        profile?['goal_type'] ?? 'Not specified';

    // Retrieve recent AI-generated plans for workout variety.
    final recentPlans = await _supabase
        .from('daily_plans')
        .select('plan_date, plan_content')
        .eq('user_id', user.id)
        .order('plan_date', ascending: false)
        .limit(7);

    // Retrieve actual completed workouts.
    final recentWorkouts = await _supabase
        .from('workout_history')
        .select(
          'exercise, activity_type, distance_km, sets, reps, weight, duration_minutes, completed_at',
        )
        .eq('user_id', user.id)
        .order('completed_at', ascending: false)
        .limit(14);

    // Build activity-specific workout context.
    final recentWorkoutContext =
        _formatWorkoutContext(recentWorkouts);

    // Select today's preferred focus.
    final selectedFocus = _selectWorkoutFocus(recentPlans);

    // Build recent plan context.
    final recentPlanContext = recentPlans.isEmpty
        ? 'No previous AI-generated daily plans are available.'
        : recentPlans.map((plan) {
            final planContent =
                (plan['plan_content'] ?? '').toString();

            return '''
Date: ${plan['plan_date']}
Plan:
${_trimPlan(planContent)}
''';
          }).join('\n---\n');

    // Identify the most recent plan's focus.
    final lastFocus = recentPlans.isEmpty
        ? 'unknown'
        : _detectLastFocus(
            recentPlans.first['plan_content'].toString(),
          );

    debugPrint('Daily Coach: Preferred activities = $preferredActivityContext');
    debugPrint('Daily Coach: Fitness level = $fitnessLevel');
    debugPrint('Daily Coach: Fitness goal = $fitnessGoal');
    debugPrint('Daily Coach: Last focus = $lastFocus');
    debugPrint('Daily Coach: Selected focus = $selectedFocus');
    debugPrint(
      'Daily Coach: Recent completed workouts = ${recentWorkouts.length}',
    );

    // Generate the initial plan.
    debugPrint('Daily Coach: Starting initial plan generation...');

    final initialPlan = await sendMessage(
      '''
You are my friendly, motivating, and personalized AI wellness coach 💜

Create my personalized Daily Wellness Coach plan for today using my saved app data.

USER FITNESS INFORMATION:
Fitness goal: $fitnessGoal
Fitness level: $fitnessLevel

USER'S PREFERRED ACTIVITIES:
$preferredActivityContext

RECENT AI DAILY PLANS:
$recentPlanContext

RECENT COMPLETED WORKOUTS (REAL USER ACTIVITY):
$recentWorkoutContext

TODAY'S SELECTED WORKOUT FOCUS:
$selectedFocus

PREVIOUS PLAN FOCUS:
$lastFocus

ACTIVITY PREFERENCE RULES:
- Prioritize activities the user explicitly selected.
- The user may select cycling, running, swimming, walking, exercising, or a combination.
- Do not recommend an unselected activity as the main workout when selected activities are available.
- If the user selected only one activity, prioritize that activity while varying duration, distance, intensity, and structure appropriately.
- If the user selected multiple activities, create meaningful variety between those activities.
- Do not assume the user owns equipment or has access to a swimming pool, gym, or other facility unless known.
- Do not force strength training when the user has not selected exercising.
- Do not force cardio activities the user has not selected.
- Recovery, safety, health background, and fitness level take priority over preferences when necessary.

FOCUS SELECTION RULES:
- Prioritize today's selected focus while respecting the user's activity preferences.
- Build the actual workout around the chosen activity and focus.
- Do not merely change the title while keeping the same workout.
- Avoid unnecessarily repeating recent exercises and workout structures.
- Consider the user's actual completed workouts, not only AI-generated plans.
- Use completion dates to consider how recently each activity was performed.
- Avoid unnecessarily training the same muscle groups on consecutive days.
- Consider recovery time, workout frequency, and training intensity.
- Do not assume that a workout was completed just because it appeared in an AI-generated plan.
- If the selected focus is inappropriate due to health background, symptoms, recovery, or fitness level, choose a safer alternative.
- Explain briefly in "Why This Workout?" if you change the focus.
- Safety, personalization, and recovery are more important than forced variety.

Make the plan personal, encouraging, lively, and easy to follow.
Use emojis naturally.
Do not invent missing personal, health, or cycle information.

Follow this exact structure:

## 🎯 Today's Focus
Give me one motivating sentence about today's goal.

## 🏋️ Today's Workout
Create a practical workout appropriate for my level, preferences, and goal.

For cardio activities include:
- Activity type
- Target duration
- Suggested distance or distance range when appropriate
- Intensity or pace guidance
- Warm-up and cool-down

For exercising include:
- Exercise name
- Sets and repetitions OR duration
- Rest time
- Warm-up and cool-down

## 🧠 Why This Workout?
Explain briefly how this plan fits my selected activities, fitness goal, recent workouts, and recent AI plans.
Explain if a different focus was chosen for recovery or safety.

## 🥗 Wellness Tip
Give me one practical nutrition, hydration, recovery, or lifestyle tip relevant to my goal.

## 🔥 Daily Motivation
End with a short, positive message that feels personal and encouraging.

PERSONALIZATION RULES:
- Adjust intensity according to my fitness level and activity level.
- Consider recovery and recent training.
- Use menstrual cycle information only if it is actually available and relevant.
- If I have reported symptoms, low energy, or discomfort, prioritize that information.
- Never assume how I feel today.
- Avoid extreme workouts, restrictive dieting, shame, or unrealistic advice.
- If rest is more appropriate, recommend rest without guilt.
- Respect available equipment and user limitations if known.

Keep the response mobile-friendly, concise, and readable.
Use Markdown headings, bold text, and bullet points correctly.
''',
    );

    debugPrint('Daily Coach: Initial plan generated successfully.');

    // Review the plan, but preserve the initial plan if review fails.
    String finalPlan = initialPlan;

    try {
      debugPrint('Daily Coach: Starting review request...');

      final reviewedPlan = await sendMessage(
        '''
You are reviewing a newly generated personalized wellness workout.

USER'S PREFERRED ACTIVITIES:
$preferredActivityContext

TODAY'S SELECTED FOCUS:
$selectedFocus

PREVIOUS PLAN FOCUS:
$lastFocus

RECENT PLANS:
$recentPlanContext

RECENT COMPLETED WORKOUTS (REAL USER ACTIVITY):
$recentWorkoutContext

NEW CANDIDATE PLAN:
$initialPlan

REVIEW REQUIREMENTS:
- Check whether the candidate respects the user's selected activity preferences.
- Check whether the candidate follows today's selected focus.
- Check whether exercises or activities are unnecessarily repeated from recent plans.
- Check whether the workout structure is too similar to recent plans.
- Compare the candidate with the user's actual completed workouts.
- Check whether the candidate repeats exercises or muscle groups that may need more recovery.
- If the candidate ignores the selected activities or is too repetitive, revise it to provide meaningful variety.
- The focus must affect the actual workout, not just the title.
- Do not force activities the user has not selected when preferred activities are available.
- Do not force a focus that is inappropriate for recovery, health background, symptoms, or fitness level.
- Keep safety and personalization more important than variety.
- Do not invent health, cycle, symptoms, equipment, or workout completion data.
- Do not treat AI-generated recommendations as completed workouts.
- Do not merely change wording or exercise order.
- If the candidate is already appropriate and sufficiently varied, keep it.

Return ONLY the final complete Daily Wellness Coach plan.
Do not include your review, critique, comparison, or explanation outside the plan.

Preserve this exact structure:

## 🎯 Today's Focus
## 🏋️ Today's Workout
## 🧠 Why This Workout?
## 🥗 Wellness Tip
## 🔥 Daily Motivation

Keep it mobile-friendly, concise, and readable.
''',
      );

      if (reviewedPlan.trim().isNotEmpty) {
        finalPlan = reviewedPlan;
      }

      debugPrint('Daily Coach: Review completed successfully.');
    } catch (error) {
      debugPrint(
        'Daily Coach: Review failed. '
        'Using initial plan instead: $error',
      );
    }

    // Save the final plan in Supabase.
    debugPrint('Daily Coach: Saving final plan to Supabase...');

    await _supabase.from('daily_plans').upsert(
      {
        'user_id': user.id,
        'plan_date': today,
        'plan_content': finalPlan,
      },
      onConflict: 'user_id,plan_date',
    );

    debugPrint('Daily Coach: Plan saved successfully.');

    return finalPlan;
  }

  // Load today's saved plan.
  Future<String?> loadTodaysSavedPlan() async {
    final user = _supabase.auth.currentUser;

    if (user == null) return null;

    final now = DateTime.now();
    final today =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    final savedPlan = await _supabase
        .from('daily_plans')
        .select('plan_content')
        .eq('user_id', user.id)
        .eq('plan_date', today)
        .maybeSingle();

    if (savedPlan == null) return null;

    return savedPlan['plan_content'] as String;
  }
}
