import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const String dbUrl =
    'https://college-8cfa3-default-rtdb.firebaseio.com/students.json';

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

  factory Student.fromJson(Map<String, dynamic> json) {
    return Student(
      name: (json['name'] ?? '-').toString(),
      major: (json['major'] ?? '-').toString(),
      gradYear: int.tryParse(json['gradYear'].toString()) ?? 0,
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
    if (decoded == null || decoded is! Map<String, dynamic>) {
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
    final added = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (context) => const AddStudentPage()),
    );
    if (added == true) {
      _refresh();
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
        tooltip: 'Добавить студента!!!',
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

      if (!mounted) return;
      if (response.statusCode == 200) {
        Navigator.pop(context, true);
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
