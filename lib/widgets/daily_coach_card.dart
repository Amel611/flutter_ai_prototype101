
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import '../services/wellness_ai_service.dart';

class DailyCoachCard extends StatefulWidget {
  const DailyCoachCard({super.key});

  @override
  State<DailyCoachCard> createState() => _DailyCoachCardState();
}

class _DailyCoachCardState extends State<DailyCoachCard> {
  final WellnessAIService _aiService = WellnessAIService();

  String? _recommendation;
  String? _error;
  bool _isLoading = false;

  Future<void> _generatePlan() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final result = await _aiService.getDailyCoachRecommendation(
        forceRefresh: _recommendation != null,
      );

      if (!mounted) return;

      setState(() {
        _recommendation = result;
      });
    } catch (e) {
      debugPrint('Daily Coach error: $e');

      if (!mounted) return;

      setState(() {
        _error = 'Could not generate or save your daily plan: $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 4,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
      ),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Colors.purple.shade800,
              Colors.deepPurple.shade500,
              Colors.purple.shade400,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: [
                  const Text(
                    '✨',
                    style: TextStyle(fontSize: 28),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Your Daily AI Coach',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 10),

              const Text(
                '💜 Your personalized wellness plan, made just for you.',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),

              const SizedBox(height: 20),

              // Initial state
              if (_recommendation == null &&
                  !_isLoading &&
                  _error == null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Text(
                    '🌟 Ready to see what your body needs today? '
                    'Let’s build your personalized workout and wellness plan!',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      height: 1.6,
                    ),
                  ),
                ),

              // AI generation loading state
              if (_isLoading)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Column(
                    children: [
                      CircularProgressIndicator(
                        color: Colors.white,
                      ),
                      SizedBox(height: 16),
                      Text(
                        '🧠 Your AI coach is preparing something for you...',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),

              // Error state
              if (_error != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    '⚠️ $_error',
                    style: const TextStyle(
                      color: Colors.white,
                      height: 1.5,
                    ),
                  ),
                ),

              // Recommendation
              if (_recommendation != null && !_isLoading)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: MarkdownBody(
                    data: _recommendation!,
                    selectable: true,
                    styleSheet: MarkdownStyleSheet(
                      p: TextStyle(
                        color: Colors.grey.shade900,
                        fontSize: 14,
                        height: 1.7,
                      ),
                      h1: TextStyle(
                        color: Colors.deepPurple.shade800,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                      h2: TextStyle(
                        color: Colors.deepPurple.shade800,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                      h3: TextStyle(
                        color: Colors.deepPurple.shade700,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                      strong: TextStyle(
                        color: Colors.deepPurple.shade800,
                        fontWeight: FontWeight.bold,
                      ),
                      listBullet: TextStyle(
                        color: Colors.deepPurple.shade600,
                        fontSize: 15,
                      ),
                      blockSpacing: 12,
                      h1Padding: const EdgeInsets.only(bottom: 6),
                      h2Padding: const EdgeInsets.only(bottom: 6),
                      h3Padding: const EdgeInsets.only(bottom: 4),
                    ),
                  ),
                ),

              const SizedBox(height: 20),

              // Button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isLoading ? null : _generatePlan,
                  icon: Icon(
                    _recommendation == null
                        ? Icons.auto_awesome
                        : Icons.refresh_rounded,
                  ),
                  label: Text(
                    _isLoading
                        ? 'Preparing your plan...'
                        : _recommendation == null
                            ? 'Generate My Daily Plan'
                            : '🔄 Refresh My Plan',
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.deepPurple.shade700,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    textStyle: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
