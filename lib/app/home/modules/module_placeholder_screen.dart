import 'package:flutter/material.dart';

import '../app_data_controller.dart';

class ModulePlaceholderScreen extends StatefulWidget {
  const ModulePlaceholderScreen({
    required this.controller,
    required this.moduleId,
    required this.title,
    required this.description,
    super.key,
  });

  final AppDataController controller;
  final String moduleId;
  final String title;
  final String description;

  @override
  State<ModulePlaceholderScreen> createState() =>
      _ModulePlaceholderScreenState();
}

class _ModulePlaceholderScreenState extends State<ModulePlaceholderScreen> {
  late final TextEditingController _noteController;

  @override
  void initState() {
    super.initState();
    _noteController = TextEditingController(
      text: widget.controller.noteForModule(widget.moduleId),
    );
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  void _save() {
    widget.controller.saveModuleNote(
      moduleId: widget.moduleId,
      note: _noteController.text,
    );
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Notas del modulo guardadas.')),
    );
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Text(widget.title, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 8),
        Text(widget.description),
        const SizedBox(height: 14),
        const Text('Pantalla base funcional para este modulo.'),
        const SizedBox(height: 10),
        TextField(
          controller: _noteController,
          minLines: 4,
          maxLines: 8,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            labelText: 'Notas operativas del modulo',
          ),
        ),
        const SizedBox(height: 10),
        FilledButton(onPressed: _save, child: const Text('Guardar notas')),
      ],
    );
  }
}
