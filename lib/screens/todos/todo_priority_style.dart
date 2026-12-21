import 'package:flutter/material.dart';

import '../../models/todo_task.dart';
import '../../theme/app_theme.dart';

Color todoPriorityColor(BuildContext context, TodoPriority priority) {
  final colors = context.statusColors;
  return switch (priority) {
    TodoPriority.high => colors.error,
    TodoPriority.normal => colors.warning,
    TodoPriority.low => colors.success,
  };
}
