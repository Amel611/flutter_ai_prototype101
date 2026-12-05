import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../widgets/rally_background.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController nameController = TextEditingController();
  final TextEditingController dobController = TextEditingController();
  final TextEditingController heightController = TextEditingController();
  final TextEditingController weightController = TextEditingController();
  final TextEditingController healthBackgroundController =
      TextEditingController();

  String? selectedGender;
  String? selectedGoal;
  String? selectedActivityLevel;
  String? selectedDietaryPreference;

  static const List<String> availableActivities = [
    'cycling',
    'running',
    'swimming',
    'walking',
    'exercising',
  ];

  final Set<String> selectedActivities = {'exercising'};

  bool periodStarted = false;
  DateTime? periodStartDate;
  bool isSavingCycle = false;
  bool isSavingProfile = false;

  static const Color white = Colors.white;
  static const Color dropdownBackground = Color(0xFF263746);

  @override
  void initState() {
    super.initState();
    _loadProfileData();
    _loadCycleData();
    _loadFitnessGoal();
  }

  @override
  void dispose() {
    nameController.dispose();
    dobController.dispose();
    heightController.dispose();
    weightController.dispose();
    healthBackgroundController.dispose();
    super.dispose();
  }

  Future<void> _selectPeriodStartDate() async {
    final now = DateTime.now();

    final pickedDate = await showDatePicker(
      context: context,
      initialDate: periodStartDate ?? now,
      firstDate: DateTime(2000),
      lastDate: now,
      helpText: 'Select period start date',
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: white,
              onPrimary: dropdownBackground,
              surface: dropdownBackground,
              onSurface: white,
            ),
          ),
          child: child!,
        );
      },
    );

    if (pickedDate != null && mounted) {
      setState(() {
        periodStartDate = pickedDate;
        periodStarted = true;
      });
    }
  }

  Future<void> _loadCycleData() async {
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) return;

      final result = await Supabase.instance.client
          .from('cycle_data')
          .select('period_start')
          .eq('user_id', user.id)
          .order('period_start', ascending: false)
          .limit(1);

      if (!mounted || result.isEmpty) return;

      final savedDate = DateTime.tryParse(
        result.first['period_start'].toString(),
      );

      if (savedDate != null) {
        setState(() {
          periodStartDate = savedDate;
          periodStarted = true;
        });
      }
    } catch (error) {
      debugPrint('Could not load cycle data: $error');
    }
  }

  Future<void> _loadProfileData() async {
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) return;

      final result = await Supabase.instance.client
          .from('profiles')
          .select(
            'full_name, dob, height, weight, health_background, gender, bmi, preferred_activities',
          )
          .eq('id', user.id)
          .maybeSingle();

      if (result == null || !mounted) return;

      setState(() {
        nameController.text = result['full_name']?.toString() ?? '';
        dobController.text = result['dob']?.toString() ?? '';
        heightController.text = result['height']?.toString() ?? '';
        weightController.text = result['weight']?.toString() ?? '';
        healthBackgroundController.text =
            result['health_background']?.toString() ?? '';

        final savedActivities = result['preferred_activities'];

        if (savedActivities is List) {
          selectedActivities
            ..clear()
            ..addAll(
              savedActivities
                  .map((item) => item.toString())
                  .where(availableActivities.contains),
            );
        }

        final savedGender = result['gender']?.toString();

        if (savedGender == 'Male' || savedGender == 'Female') {
          selectedGender = savedGender;
        }
      });
    } catch (error) {
      debugPrint('Could not load profile data: $error');
    }
  }

  Future<void> _loadFitnessGoal() async {
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) return;

      final result = await Supabase.instance.client
          .from('fitness_goal')
          .select('goal, activity_level, dietary_preference')
          .eq('user_id', user.id)
          .limit(1);

      if (result.isEmpty || !mounted) return;

      final savedGoal = result.first['goal'] as String?;
      final savedActivityLevel =
          result.first['activity_level'] as String?;
      final savedDietaryPreference =
          result.first['dietary_preference'] as String?;

      const validPreferences = [
        'No preference',
        'High protein',
        'Vegetarian',
        'Vegan',
        'Dairy-free',
        'Gluten-free',
        'Low-Salt',
      ];

      setState(() {
        if (savedGoal != null) {
          selectedGoal = savedGoal;
        }

        if (savedActivityLevel != null) {
          selectedActivityLevel = savedActivityLevel;
        }

        if (savedDietaryPreference != null &&
            validPreferences.contains(savedDietaryPreference)) {
          selectedDietaryPreference = savedDietaryPreference;
        }
      });
    } catch (error) {
      debugPrint('Could not load fitness goal: $error');
    }
  }

  Future<void> _saveCycleData() async {
    if (periodStartDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select your period start date.'),
        ),
      );
      return;
    }

    if (isSavingCycle) return;

    setState(() {
      isSavingCycle = true;
    });

    try {
      final user = Supabase.instance.client.auth.currentUser;

      if (user == null) {
        throw Exception('Please log in before saving cycle data.');
      }

      final date = periodStartDate!;
      final formattedDate =
          '${date.year}-${date.month.toString().padLeft(2, '0')}-'
          '${date.day.toString().padLeft(2, '0')}';

      final existing = await Supabase.instance.client
          .from('cycle_data')
          .select('id')
          .eq('user_id', user.id)
          .order('period_start', ascending: false)
          .limit(1);

      if (existing.isNotEmpty) {
        final existingId = existing.first['id'];

        final updated = await Supabase.instance.client
            .from('cycle_data')
            .update({'period_start': formattedDate})
            .eq('id', existingId)
            .eq('user_id', user.id)
            .select();

        if (updated.isEmpty) {
          throw Exception(
            'No cycle record was updated. Check the UPDATE RLS policy.',
          );
        }

        debugPrint('Updated cycle rows: $updated');
      } else {
        final inserted = await Supabase.instance.client
            .from('cycle_data')
            .insert({
              'user_id': user.id,
              'period_start': formattedDate,
            })
            .select()
            .single();

        debugPrint('Inserted cycle row: $inserted');
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Period start date saved successfully!'),
        ),
      );
    } catch (error) {
      debugPrint('Cycle save error: $error');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not save cycle data: $error'),
          duration: const Duration(seconds: 8),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          isSavingCycle = false;
        });
      }
    }
  }

  Future<void> _saveFitnessGoal() async {
    final user = Supabase.instance.client.auth.currentUser;

    if (user == null) {
      throw Exception('Please log in before saving your fitness goal.');
    }

    if (selectedGoal == null || selectedActivityLevel == null) {
      throw Exception('Please select a fitness goal and activity level.');
    }

    final supabase = Supabase.instance.client;

    final existing = await supabase
        .from('fitness_goal')
        .select('id')
        .eq('user_id', user.id)
        .limit(1);

    final goalData = <String, dynamic>{
      'user_id': user.id,
      'goal': selectedGoal,
      'activity_level': selectedActivityLevel,
      'dietary_preference': selectedDietaryPreference,
    };

    if (existing.isNotEmpty) {
      final existingId = existing.first['id'];

      final updated = await supabase
          .from('fitness_goal')
          .update(goalData)
          .eq('id', existingId)
          .eq('user_id', user.id)
          .select();

      if (updated.isEmpty) {
        throw Exception(
          'No fitness goal was updated. Check your RLS policy.',
        );
      }

      debugPrint('Updated fitness goal: $updated');
    } else {
      final inserted = await supabase
          .from('fitness_goal')
          .insert(goalData)
          .select()
          .single();

      debugPrint('Inserted fitness goal: $inserted');
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;
    if (isSavingProfile) return;

    final height = double.tryParse(heightController.text.trim());
    final weight = double.tryParse(weightController.text.trim());

    if (nameController.text.trim().isEmpty ||
        dobController.text.trim().isEmpty ||
        selectedGender == null ||
        height == null ||
        weight == null ||
        height <= 0 ||
        weight <= 0 ||
        selectedGoal == null ||
        selectedActivityLevel == null ||
        selectedActivities.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please complete all required fields and select at least one activity.',
          ),
        ),
      );
      return;
    }

    setState(() {
      isSavingProfile = true;
    });

    try {
      final supabase = Supabase.instance.client;
      final user = supabase.auth.currentUser;

      if (user == null) {
        throw Exception('Please log in before saving your profile.');
      }

      // Recalculate BMI using the latest height and weight.
      // Height is entered in centimetres.
      final bmi = weight / ((height / 100) * (height / 100));
      final roundedBmi = double.parse(bmi.toStringAsFixed(2));

      final profileData = <String, dynamic>{
        'id': user.id,
        'full_name': nameController.text.trim(),
        'dob': dobController.text.trim(),
        'gender': selectedGender,
        'height': height,
        'weight': weight,
        'bmi': roundedBmi,
        'health_background': healthBackgroundController.text.trim(),
        'goal_type': selectedGoal,
        'fitness_level': selectedActivityLevel,
        'preferred_activities': availableActivities
            .where(selectedActivities.contains)
            .toList(),
      };

      // Save latest wellness profile information.
      await supabase.from('profiles').upsert(profileData);

      // Synchronize the public display name.
      await supabase
          .from('public_profiles')
          .update({
            'display_name': nameController.text.trim(),
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('user_id', user.id);

      await _saveFitnessGoal();

      // Check the latest historical measurement.
      try {
        final latestProgress = await supabase
            .from('progress')
            .select('weight, bmi, notes')
            .eq('user_id', user.id)
            .order('recorded_at', ascending: false)
            .limit(1);

        final latestWeight = latestProgress.isEmpty
            ? null
            : double.tryParse(
                latestProgress.first['weight']?.toString() ?? '',
              );

        final latestBmi = latestProgress.isEmpty
            ? null
            : double.tryParse(
                latestProgress.first['bmi']?.toString() ?? '',
              );

        final latestNotes = latestProgress.isEmpty
            ? null
            : latestProgress.first['notes']?.toString();

        final currentNotes = 'Height: ${height.toStringAsFixed(1)} cm.';

        // Compare height as well as weight and BMI.
        final measurementChanged = latestProgress.isEmpty ||
            latestWeight == null ||
            latestBmi == null ||
            latestNotes != currentNotes ||
            (latestWeight - weight).abs() > 0.001 ||
            (latestBmi - roundedBmi).abs() > 0.001;

        if (measurementChanged) {
          await supabase.from('progress').insert({
            'user_id': user.id,
            'weight': weight,
            'bmi': roundedBmi,
            'notes': currentNotes,
            'recorded_at': DateTime.now().toUtc().toIso8601String(),
          });

          debugPrint(
            'Progress measurement saved: '
            'weight=$weight kg, height=$height cm, BMI=$roundedBmi',
          );
        } else {
          debugPrint(
            'No measurement change detected. '
            'Existing progress history was kept.',
          );
        }
      } catch (progressError) {
        debugPrint(
          'Profile saved, but progress history could not be saved: '
          '$progressError',
        );

        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Profile saved, but progress history could not be saved: '
              '$progressError',
            ),
            duration: const Duration(seconds: 8),
          ),
        );
        return;
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Profile saved successfully! Current BMI: $roundedBmi',
          ),
        ),
      );
    } catch (error) {
      debugPrint('Profile save error: $error');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not save profile: $error'),
          duration: const Duration(seconds: 8),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          isSavingProfile = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final showMenstrualTracker =
        (selectedGender ?? '').trim().toLowerCase() == 'female';

    return Theme(
      data: Theme.of(context).copyWith(
        textTheme: Theme.of(context).textTheme.apply(
          bodyColor: white,
          displayColor: white,
        ),
        iconTheme: const IconThemeData(
          color: white,
        ),
        dividerColor: white,
        listTileTheme: const ListTileThemeData(
          textColor: white,
          iconColor: white,
        ),
        inputDecorationTheme: const InputDecorationTheme(
          labelStyle: TextStyle(color: white),
          floatingLabelStyle: TextStyle(color: white),
          hintStyle: TextStyle(color: white),
          helperStyle: TextStyle(color: white),
          errorStyle: TextStyle(color: white),
          enabledBorder: OutlineInputBorder(
            borderSide: BorderSide(color: white),
          ),
          focusedBorder: OutlineInputBorder(
            borderSide: BorderSide(color: white, width: 2),
          ),
          errorBorder: OutlineInputBorder(
            borderSide: BorderSide(color: white),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderSide: BorderSide(color: white, width: 2),
          ),
          border: OutlineInputBorder(
            borderSide: BorderSide(color: white),
          ),
        ),
        switchTheme: SwitchThemeData(
          thumbColor: WidgetStateProperty.all(white),
          trackColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? white.withValues(alpha: 0.4)
                : white.withValues(alpha: 0.2),
          ),
        ),
        colorScheme: Theme.of(context).colorScheme.copyWith(
          primary: white,
          onSurface: white,
        ),
      ),
      child: RallyBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            iconTheme: const IconThemeData(color: white),
            title: const Text(
              'Your Profile',
              style: TextStyle(color: white),
            ),
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Tell us about yourself',
                      style: TextStyle(
                        color: white,
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'This information will help Wellness AI create a personalized plan for you.',
                      style: TextStyle(
                        fontSize: 15,
                        color: white,
                      ),
                    ),
                    const SizedBox(height: 25),

                    // Name
                    TextFormField(
                      controller: nameController,
                      style: const TextStyle(color: white),
                      cursorColor: white,
                      decoration: const InputDecoration(
                        labelText: 'Name',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Date of Birth
                    TextFormField(
                      controller: dobController,
                      readOnly: true,
                      style: const TextStyle(color: white),
                      cursorColor: white,
                      decoration: const InputDecoration(
                        labelText: 'Date of Birth',
                        border: OutlineInputBorder(),
                        suffixIcon: Icon(
                          Icons.calendar_today,
                          color: white,
                        ),
                      ),
                      onTap: () async {
                        final pickedDate = await showDatePicker(
                          context: context,
                          initialDate: DateTime(2000),
                          firstDate: DateTime(1920),
                          lastDate: DateTime.now(),
                          builder: (context, child) {
                            return Theme(
                              data: Theme.of(context).copyWith(
                                colorScheme: const ColorScheme.dark(
                                  primary: white,
                                  onPrimary: dropdownBackground,
                                  surface: dropdownBackground,
                                  onSurface: white,
                                ),
                              ),
                              child: child!,
                            );
                          },
                        );

                        if (pickedDate != null && mounted) {
                          setState(() {
                            dobController.text =
                                '${pickedDate.year}-'
                                '${pickedDate.month.toString().padLeft(2, '0')}-'
                                '${pickedDate.day.toString().padLeft(2, '0')}';
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 16),

                    // Gender
                    DropdownButtonFormField<String>(
                      initialValue: selectedGender,
                      style: const TextStyle(color: white),
                      dropdownColor: dropdownBackground,
                      iconEnabledColor: white,
                      decoration: const InputDecoration(
                        labelText: 'Gender',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'Male',
                          child: Text(
                            'Male',
                            style: TextStyle(color: white),
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'Female',
                          child: Text(
                            'Female',
                            style: TextStyle(color: white),
                          ),
                        ),
                      ],
                      onChanged: (value) {
                        setState(() {
                          selectedGender = value;
                        });
                      },
                    ),
                    const SizedBox(height: 16),

                    // Height
                    TextFormField(
                      controller: heightController,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(color: white),
                      cursorColor: white,
                      decoration: const InputDecoration(
                        labelText: 'Height (cm)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Weight
                    TextFormField(
                      controller: weightController,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(color: white),
                      cursorColor: white,
                      decoration: const InputDecoration(
                        labelText: 'Weight (kg)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Health Background
                    TextFormField(
                      controller: healthBackgroundController,
                      maxLines: 3,
                      style: const TextStyle(color: white),
                      cursorColor: white,
                      decoration: const InputDecoration(
                        labelText: 'Health Background',
                        hintText:
                            'Tell us about any relevant health conditions or concerns',
                        border: OutlineInputBorder(),
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Preferred Activities
                    const Text(
                      'What activities would you like to focus on?',
                      style: TextStyle(
                        color: Color.fromARGB(255, 255, 255, 255),
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Select all that interest you. Wellness AI will use these preferences when creating your daily plans.',
                      style: TextStyle(color: white),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: availableActivities.map((activity) {
                        final selected =
                            selectedActivities.contains(activity);

                        return FilterChip(
                          label: Text(
                            activity[0].toUpperCase() +
                                activity.substring(1),
                            style: TextStyle(
                              color: selected ? const Color.fromARGB(255, 161, 15, 167) : white,
                            ),
                          ),
                          selected: selected,
                          checkmarkColor: const Color.fromARGB(255, 125, 37, 167),
                          selectedColor: white,
                          backgroundColor: Colors.transparent,
                          side: const BorderSide(color: Color.fromARGB(255, 55, 52, 196)),
                          onSelected: (value) {
                            setState(() {
                              if (value) {
                                selectedActivities.add(activity);
                              } else {
                                selectedActivities.remove(activity);
                              }
                            });
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 20),

                    // Fitness Goal
                    DropdownButtonFormField<String>(
                      initialValue: selectedGoal,
                      style: const TextStyle(color: white),
                      dropdownColor: dropdownBackground,
                      iconEnabledColor: white,
                      decoration: const InputDecoration(
                        labelText: 'Fitness Goal',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'Lose Weight',
                          child: Text(
                            'Lose Weight',
                            style: TextStyle(color: white),
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'Maintain Weight',
                          child: Text(
                            'Maintain Weight',
                            style: TextStyle(color: white),
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'Build Muscle',
                          child: Text(
                            'Build Muscle',
                            style: TextStyle(color: white),
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'Improve Fitness',
                          child: Text(
                            'Improve Fitness',
                            style: TextStyle(color: white),
                          ),
                        ),
                      ],
                      onChanged: (value) {
                        setState(() {
                          selectedGoal = value;
                        });
                      },
                    ),
                    const SizedBox(height: 16),

                    // Activity Level
                    DropdownButtonFormField<String>(
                      initialValue: selectedActivityLevel,
                      style: const TextStyle(color: white),
                      dropdownColor: dropdownBackground,
                      iconEnabledColor: white,
                      decoration: const InputDecoration(
                        labelText: 'Activity Level',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'Beginner',
                          child: Text(
                            'Beginner',
                            style: TextStyle(color: white),
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'Lightly Active',
                          child: Text(
                            'Lightly Active',
                            style: TextStyle(color: white),
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'Moderately Active',
                          child: Text(
                            'Moderately Active',
                            style: TextStyle(color: white),
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'Very Active',
                          child: Text(
                            'Very Active',
                            style: TextStyle(color: white),
                          ),
                        ),
                      ],
                      onChanged: (value) {
                        setState(() {
                          selectedActivityLevel = value;
                        });
                      },
                    ),
                    const SizedBox(height: 16),

                    // Dietary Preference
                    DropdownButtonFormField<String>(
                      initialValue: selectedDietaryPreference,
                      style: const TextStyle(color: white),
                      dropdownColor: dropdownBackground,
                      iconEnabledColor: white,
                      decoration: const InputDecoration(
                        labelText: 'Dietary Preference',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'No preference',
                          child: Text(
                            'No preference',
                            style: TextStyle(color: white),
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'High protein',
                          child: Text(
                            'High protein',
                            style: TextStyle(color: white),
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'Vegetarian',
                          child: Text(
                            'Vegetarian',
                            style: TextStyle(color: white),
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'Vegan',
                          child: Text(
                            'Vegan',
                            style: TextStyle(color: white),
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'Dairy-free',
                          child: Text(
                            'Dairy-free',
                            style: TextStyle(color: white),
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'Gluten-free',
                          child: Text(
                            'Gluten-free',
                            style: TextStyle(color: white),
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'Low-Salt',
                          child: Text(
                            'Low-Salt',
                            style: TextStyle(color: white),
                          ),
                        ),
                      ],
                      onChanged: (value) {
                        setState(() {
                          selectedDietaryPreference = value;
                        });
                      },
                    ),

                    // Menstrual Cycle Tracker
                    if (showMenstrualTracker) ...[
                      const SizedBox(height: 24),
                      const Divider(
                        color: white,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Menstrual Cycle Tracker',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: white,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Track your period start date to help personalize '
                        'your wellness and workout recommendations.',
                        style: TextStyle(color: white),
                      ),
                      const SizedBox(height: 12),

                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Has your period started?',
                          style: TextStyle(color: white),
                        ),
                        value: periodStarted,
                        activeThumbColor: white,
                        activeTrackColor: white.withValues(alpha: 0.4),
                        onChanged: (value) {
                          setState(() {
                            periodStarted = value;

                            if (!value) {
                              periodStartDate = null;
                            }
                          });
                        },
                      ),

                      if (periodStarted) ...[
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text(
                            'Period start date',
                            style: TextStyle(color: white),
                          ),
                          subtitle: Text(
                            periodStartDate == null
                                ? 'Please select the date'
                                : '${periodStartDate!.year}-'
                                  '${periodStartDate!.month.toString().padLeft(2, '0')}-'
                                  '${periodStartDate!.day.toString().padLeft(2, '0')}',
                            style: const TextStyle(
                              color: Color.fromARGB(255, 248, 247, 250),
                            ),
                          ),
                          trailing: const Icon(
                            Icons.calendar_month,
                            color: white,
                          ),
                          onTap: _selectPeriodStartDate,
                        ),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed:
                                isSavingCycle ? null : _saveCycleData,
                            child: Text(
                              isSavingCycle
                                  ? 'Saving...'
                                  : 'Save Period Date',
                              style: const TextStyle(
                                fontSize: 16,
                                color: Color.fromARGB(255, 27, 4, 129),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],

                    const SizedBox(height: 25),

                    // Continue Button
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed:
                            isSavingProfile ? null : _saveProfile,
                        child: Text(
                          isSavingProfile ? 'Saving...' : 'Continue',
                          style: const TextStyle(
                            fontSize: 16,
                            color: Color.fromARGB(255, 27, 4, 129),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}