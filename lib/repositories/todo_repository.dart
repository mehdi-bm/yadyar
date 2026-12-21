import '../database/database_helper.dart';
import '../models/todo_task.dart';

class TodoRepository {
  TodoRepository({DatabaseHelper? databaseHelper})
    : _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _databaseHelper;
  static const _table = DatabaseHelper.tableTodoTasks;

  Future<List<TodoTask>> getAll() async {
    final db = await _databaseHelper.database;
    final rows = await db.query(
      _table,
      orderBy: 'isCompleted, dueDate IS NULL, dueDate, priority DESC, id DESC',
    );
    return rows.map(TodoTask.fromMap).toList();
  }

  Future<void> save(TodoTask task) async {
    final db = await _databaseHelper.database;
    final id = task.id;
    if (id == null) {
      await db.insert(_table, task.editableFields);
    } else {
      await db.update(
        _table,
        task.editableFields,
        where: 'id = ?',
        whereArgs: [id],
      );
    }
  }

  Future<void> setCompleted(int id, bool isCompleted) async {
    final db = await _databaseHelper.database;
    await db.update(
      _table,
      {'isCompleted': isCompleted ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> delete(int id) async {
    final db = await _databaseHelper.database;
    await db.delete(_table, where: 'id = ?', whereArgs: [id]);
  }
}
