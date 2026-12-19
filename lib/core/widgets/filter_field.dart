import 'package:diacritic/diacritic.dart';
import 'package:material_ui/material_ui.dart';

String searchKey(String value) => removeDiacritics(value.toLowerCase().trim());

class FilterField extends StatefulWidget {
  const FilterField({super.key, required this.hint, required this.onChanged});
  final String hint;
  final ValueChanged<String> onChanged;
  @override
  State<FilterField> createState() => _FilterFieldState();
}

class _FilterFieldState extends State<FilterField> {
  final controller = TextEditingController();
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    textInputAction: TextInputAction.search,
    onChanged: (value) {
      setState(() {});
      widget.onChanged(searchKey(value));
    },
    decoration: InputDecoration(
      hintText: widget.hint,
      prefixIcon: const Icon(Icons.search_rounded),
      suffixIcon: controller.text.isEmpty
          ? null
          : IconButton(
              tooltip: 'Clear search',
              onPressed: () {
                setState(controller.clear);
                widget.onChanged('');
              },
              icon: const Icon(Icons.close_rounded),
            ),
    ),
  );
}
