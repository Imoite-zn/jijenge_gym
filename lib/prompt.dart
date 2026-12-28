import 'package:flutter/material.dart';

import 'theme.dart';
import 'workout/exercise.dart';

/// Full-page empty state: a figure, what is missing and how to add it.
class Prompt extends StatelessWidget {
  const Prompt({
    super.key,
    required this.title,
    required this.message,
    required this.action,
    required this.onPressed,
  });

  final String title;
  final String message;
  final String action;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: context.colors.field,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Image.asset(
              thumbnailOf('stand', context),
              excludeFromSemantics: true,
              filterQuality: FilterQuality.medium,
            ),
          ),
          Container(
            color: context.colors.page,
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 8),
                Text(message, style: Theme.of(context).textTheme.bodyLarge),
                const SizedBox(height: 18),
                FilledButton(onPressed: onPressed, child: Text(action)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
