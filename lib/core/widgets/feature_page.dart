import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../theme/sidewave_theme.dart';
import '../../features/catalog/catalog.dart';
import 'record_art.dart';

const accent = SidewaveColors.highlight,
    muted = SidewaveColors.muted,
    panel = SidewaveColors.panel,
    ink = SidewaveColors.ink,
    tonal = Color(0xff463458);

Widget space(double h) => SizedBox(height: h);
Widget label(
  String value, {
  double size = 16,
  Color? color,
  bool center = false,
  FontWeight weight = FontWeight.w700,
}) => Text(
  value,
  textAlign: center ? TextAlign.center : TextAlign.start,
  style: TextStyle(
    fontSize: size,
    fontWeight: weight,
    color: color,
    letterSpacing: size >= 20 ? -.65 : 0,
    height: 1.28,
  ),
);
Widget caption(String value, {bool center = false}) => label(
  value,
  size: 15,
  color: muted,
  weight: FontWeight.w400,
  center: center,
);
Widget sleeve(int i, [double size = 48]) => Center(
  child: SizedBox.square(
    dimension: size,
    child: RecordArt(
      track: catalog[i].id,
      color: catalog[i].color,
      rotation: -.35,
      radius: size * .1,
    ),
  ),
);
Widget primary(String text, VoidCallback? tap, {bool secondary = false}) =>
    SizedBox(
      width: double.infinity,
      child: FilledButton(
        style: FilledButton.styleFrom(
          minimumSize: const Size(46, 50),
          backgroundColor: secondary ? tonal : accent,
          foregroundColor: secondary ? accent : ink,
        ),
        onPressed: tap,
        child: Text(text, textAlign: TextAlign.center),
      ),
    );
Widget action(String title, IconData icon, VoidCallback tap) =>
    IconButton(tooltip: title, onPressed: tap, icon: Icon(icon));
Widget badge(IconData icon) => Container(
  width: 46,
  height: 46,
  alignment: Alignment.center,
  decoration: BoxDecoration(
    color: panel,
    borderRadius: BorderRadius.circular(12),
  ),
  child: Icon(icon, color: accent),
);
Widget featureRow(
  String title, {
  String? detail,
  Widget? art,
  Widget? end,
  VoidCallback? tap,
}) => ListTile(
  contentPadding: EdgeInsets.zero,
  minVerticalPadding: 10,
  leading: art == null ? null : SizedBox.square(dimension: 48, child: art),
  title: label(title),
  subtitle: detail == null ? null : caption(detail),
  trailing:
      end ?? (tap == null ? null : const Icon(Icons.chevron_right_rounded)),
  onTap: tap,
);

Widget pills(
  List<String> options,
  int selected,
  ValueChanged<int> pick, {
  bool compact = false,
}) => SingleChildScrollView(
  scrollDirection: Axis.horizontal,
  child: Row(
    children: [
      for (final (i, name) in options.indexed)
        Padding(
          padding: EdgeInsets.only(
            right: compact ? (i == options.length - 1 ? 0 : 6) : 8,
          ),
          child: ChoiceChip(
            showCheckmark: false,
            label: Text(name),
            labelPadding: const EdgeInsets.symmetric(horizontal: 4),
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 5 : 9,
              vertical: 9,
            ),
            visualDensity: VisualDensity.standard,
            selected: i == selected,
            onSelected: (_) => pick(i),
          ),
        ),
    ],
  ),
);
void notice(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(14, 0, 14, 84),
        content: Text(message),
        duration: const Duration(seconds: 2),
      ),
    );
}

Future<int?> choose(
  BuildContext context,
  String title,
  List<String> options, {
  List<IconData>? icons,
  int? selected,
}) => showModalBottomSheet<int>(
  context: context,
  useRootNavigator: true,
  useSafeArea: true,
  isScrollControlled: options.length >= 7,
  showDragHandle: true,
  backgroundColor: panel,
  builder: (ctx) => SafeArea(
    child: ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
      children: [
        ListTile(
          title: label(title, size: 22),
          trailing: action('Close', Icons.close, () => Navigator.pop(ctx)),
        ),
        for (final (i, value) in options.indexed)
          ListTile(
            leading: icons == null ? null : Icon(icons[i]),
            title: Text(value),
            selected: i == selected,
            trailing: i == selected ? const Icon(Icons.check) : null,
            onTap: () => Navigator.pop(ctx, i),
          ),
      ],
    ),
  ),
);
void back(BuildContext context, [String fallback = '/home']) =>
    context.canPop() ? context.pop() : context.go(fallback);

class FeaturePage extends StatelessWidget {
  const FeaturePage(
    this.title,
    this.content, {
    super.key,
    this.trailing,
    this.tint,
    this.bottom,
    this.controller,
    this.fallback = '/home',
    this.onBack,
  });
  final String? title;
  final List<Widget> content;
  final Widget? trailing, bottom;
  final ScrollController? controller;
  final Color? tint;
  final String fallback;
  final VoidCallback? onBack;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: title == null
        ? null
        : AppBar(
            title: Text(title!),
            centerTitle: false,
            titleSpacing: 2,
            backgroundColor: tint,
            leading: BackButton(
              onPressed: onBack ?? () => back(context, fallback),
            ),
            actions: [?trailing],
          ),
    body: DecoratedBox(
      decoration: BoxDecoration(
        gradient: tint == null
            ? null
            : LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [tint!, SidewaveColors.canvas],
                stops: const [0, .48],
              ),
      ),
      child: SafeArea(
        top: title == null,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                controller: controller,
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
                children: content,
              ),
            ),
            if (bottom != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 17),
                child: bottom,
              ),
          ],
        ),
      ),
    ),
  );
}

class Composer extends StatefulWidget {
  const Composer(this.hint, this.send, {super.key, this.attach});
  final String hint;
  final ValueChanged<String> send;
  final VoidCallback? attach;
  @override
  State<Composer> createState() => _ComposerState();
}

class _ComposerState extends State<Composer> {
  final input = TextEditingController();
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  void submit() {
    final value = input.text.trim();
    if (value.isEmpty) return;
    widget.send(value);
    input.clear();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: input,
    onSubmitted: (_) => submit(),
    textInputAction: TextInputAction.send,
    decoration: InputDecoration(
      hintText: widget.hint,
      enabledBorder: OutlineInputBorder(
        borderSide: BorderSide.none,
        borderRadius: BorderRadius.circular(28),
      ),
      prefixIcon: widget.attach == null
          ? null
          : action('Attach', Icons.add_circle_outline, widget.attach!),
      suffixIcon: action('Send', Icons.send_outlined, submit),
    ),
  );
}
