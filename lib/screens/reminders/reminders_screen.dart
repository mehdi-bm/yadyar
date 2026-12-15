import 'package:flutter/material.dart';

import '../../models/note.dart';
import '../../models/reminder.dart';
import '../../repositories/note_repository.dart';
import '../../repositories/reminder_repository.dart';
import '../../utils/date_formatter.dart';
import '../notes/note_edit_screen.dart';
import 'reminder_edit_screen.dart';

class RemindersScreen extends StatefulWidget {
  const RemindersScreen({
    super.key,
    required this.repository,
    required this.noteRepository,
  });

  final ReminderRepository repository;
  final NoteRepository noteRepository;

  @override
  State<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends State<RemindersScreen> {
  late Future<List<({Reminder reminder, Note? note})>> _entries = _load();

  Future<List<({Reminder reminder, Note? note})>> _load() async {
    final reminders = await widget.repository.getAll();
    final notes = await widget.noteRepository.getAll();
    final notesById = {
      for (final note in notes.where((n) => !n.isDeleted)) note.id: note,
    };
    return [
      for (final reminder in reminders)
        if (reminder.noteId == null || notesById.containsKey(reminder.noteId))
          (reminder: reminder, note: notesById[reminder.noteId]),
    ];
  }

  Future<void> _open(Widget screen) async {
    await Navigator.of(
      context,
    ).push<void>(MaterialPageRoute(builder: (_) => screen));
    if (mounted) setState(() => _entries = _load());
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('یادآورها')),
    floatingActionButton: FloatingActionButton(
      tooltip: 'یادآور جدید',
      onPressed: () => _open(ReminderEditScreen(repository: widget.repository)),
      child: const Icon(Icons.add_alarm),
    ),
    body: FutureBuilder(
      future: _entries,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: TextButton(
              onPressed: () => setState(() => _entries = _load()),
              child: const Text('بارگذاری یادآورها انجام نشد. تلاش دوباره'),
            ),
          );
        }
        final entries = snapshot.data;
        if (entries == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (entries.isEmpty) {
          return const Center(child: Text('هنوز یادآوری ثبت نشده است.'));
        }
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 84),
          itemCount: entries.length,
          itemBuilder: (context, index) {
            final (:reminder, :note) = entries[index];
            return ListTile(
              leading: Icon(
                note == null ? Icons.alarm_outlined : Icons.note_outlined,
              ),
              title: Text(note?.title ?? reminder.title),
              subtitle: Text(
                formatJalaliDateTime(
                  reminder.nextOccurrence() ?? reminder.dateTime,
                ),
              ),
              trailing: const Icon(Icons.chevron_left),
              onTap: () => _open(
                note == null
                    ? ReminderEditScreen(
                        repository: widget.repository,
                        reminder: reminder,
                      )
                    : NoteEditScreen(note: note),
              ),
            );
          },
        );
      },
    ),
  );
}
