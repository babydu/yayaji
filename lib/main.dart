import 'package:flutter/material.dart';

import 'app.dart';
import 'data/db/app_database.dart';
import 'state/app_state.dart';
import 'state/reminder_controller.dart';
import 'state/timer_notification_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final database = await AppDatabase.open();
  final state = AppState(database);
  await state.load();
  final reminders = ReminderController(state);
  runApp(
    YayaApp(
      state: state,
      reminders: reminders,
      timers: TimerNotificationController(state),
    ),
  );
}
