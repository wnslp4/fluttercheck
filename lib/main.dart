import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const String dbUrl =
    'https://college-8cfa3-default-rtdb.firebaseio.com/students.json';

// Уникальное имя твоего канала в ntfy.sh (при желании можешь поменять)
const String ntfyTopic = 'lobanova-students-6767';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Студенты',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color.fromARGB(255, 115, 205, 233),
        ),
        useMaterial3: true,
      ),
      home: const StudentsPage(),
    );
  }
}

class Student {
  final String name;
  final String major;
  final int gradYear;

  Student({
    required this.name,
    required this.major,
    required this.gradYear,
  });

  factory Student.fromJson(Map json) {
    return Student(
      name: (json['name'] ?? '-').toString(),
      major: (json['major'] ?? '-').toString(),
      gradYear: int.tryParse((json['gradYear'] ?? '0').toString()) ?? 0,
    );
  }
}

// =======================
// ЭКРАН 1: Список (FutureBuilder)
// =======================
class StudentsPage extends StatefulWidget {
  const StudentsPage({super.key});

  @override
  State<StudentsPage> createState() => _StudentsPageState();
}

class _StudentsPageState extends State<StudentsPage> {
  late Future<List<Student>> _studentsFuture;

  @override
  void initState() {
    super.initState();
    _studentsFuture = _fetchStudents();
  }

  Future<List<Student>> _fetchStudents() async {
    final response = await http.get(Uri.parse(dbUrl));
    if (response.statusCode != 200) {
      throw Exception('Ошибка загрузки: ${response.statusCode}');
    }

    final decoded = jsonDecode(response.body);
    if (decoded == null || decoded is! Map) {
      return [];
    }

    return decoded.values
        .where((e) => e is Map)
        .map((e) => Student.fromJson(Map.from(e as Map)))
        .toList();
  }

  void _refresh() {
    setState(() {
      _studentsFuture = _fetchStudents();
    });
  }

  Future<void> _openAddPage() async {
    final addedName = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const AddStudentPage()),
    );
    if (addedName is String && addedName.isNotEmpty) {
      _refresh();
      if (!mounted) return;
      NotificationService.showNewStudent(context, addedName);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Студенты'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        actions: [
          IconButton(
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
            tooltip: 'Обновить',
          ),
        ],
      ),
      body: FutureBuilder<List<Student>>(
        future: _studentsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text('Ошибка: ${snapshot.error}'),
              ),
            );
          }

          final students = snapshot.data ?? [];
          if (students.isEmpty) {
            return const Center(child: Text('Студентов пока нет.'));
          }

          return ListView.separated(
            itemCount: students.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final s = students[index];
              return ListTile(
                leading: const Icon(Icons.person),
                title: Text(s.name),
                subtitle: Text('${s.major} • выпуск ${s.gradYear}'),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _openAddPage,
        tooltip: 'Добавить студента',
        child: const Icon(Icons.add),
      ),
    );
  }
}

// =======================
// ЭКРАН 2: Добавление (Navigator)
// =======================
class AddStudentPage extends StatefulWidget {
  const AddStudentPage({super.key});

  @override
  State<AddStudentPage> createState() => _AddStudentPageState();
}

class _AddStudentPageState extends State<AddStudentPage> {
  final _nameCtrl = TextEditingController();
  final _majorCtrl = TextEditingController();
  final _yearCtrl = TextEditingController();
  bool _saving = false;

  Future<void> _saveStudent() async {
    final name = _nameCtrl.text.trim();
    final major = _majorCtrl.text.trim();
    final year = int.tryParse(_yearCtrl.text.trim());

    if (name.isEmpty || major.isEmpty || year == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Заполни все поля корректно')),
      );
      return;
    }

    setState(() => _saving = true);

    try {
      final response = await http.post(
        Uri.parse(dbUrl),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'name': name,
          'major': major,
          'gradYear': year,
        }),
      );

      if (response.statusCode == 200) {
        await NotificationService.sendGlobalPush(name, major, year);
        if (!mounted) return;
        Navigator.pop(context, name);
      } else {
        throw Exception('Код ответа: ${response.statusCode}');
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось сохранить: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _majorCtrl.dispose();
    _yearCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Добавить студента'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(labelText: 'Имя'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _majorCtrl,
              decoration: const InputDecoration(labelText: 'Специальность'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _yearCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Год выпуска'),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _saving ? null : _saveStudent,
                child: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Сохранить'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =======================
// СЕРВИС УВЕДОМЛЕНИЙ (внутри приложения + ntfy.sh)
// =======================
class NotificationService {
  // Общий push через HTTP на все устройства, подписанные на канал ntfy.sh
  static Future<void> sendGlobalPush(
    String name,
    String major,
    int year,
  ) async {
    try {
      await http.post(
        Uri.parse('https://ntfy.sh/$ntfyTopic'),
        body: utf8.encode('Новый студент: $name ($major, выпуск $year)'),
      );
    } catch (_) {
      // Если пуш-сервис временно недоступен, сохранение в Firebase не ломается
    }
  }

  // Всплывающее push-уведомление поверх экранов внутри самого приложения
  static void showNewStudent(BuildContext context, String studentName) {
    final overlay = Overlay.of(context);
    late OverlayEntry entry;

    entry = OverlayEntry(
      builder: (context) => Positioned(
        top: MediaQuery.of(context).padding.top + 16,
        left: 16,
        right: 16,
        child: Material(
          color: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: const Color(0xFF1F2937),
              borderRadius: BorderRadius.circular(14),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 12,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.notifications_active,
                  color: Color.fromARGB(255, 115, 205, 233),
                  size: 28,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Новая запись добавлена',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Студент "$studentName" сохранён в Firebase',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () {
                    if (entry.mounted) entry.remove();
                  },
                  icon: const Icon(Icons.close, color: Colors.white54, size: 20),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    overlay.insert(entry);

    Future.delayed(const Duration(seconds: 4), () {
      if (entry.mounted) {
        entry.remove();
      }
    });
  }
}
