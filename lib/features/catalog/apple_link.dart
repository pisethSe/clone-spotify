import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'apple_link_native.dart'
    if (dart.library.js_interop) 'apple_link_web.dart';

class AppleLink extends StatelessWidget {
  const AppleLink(this.link, {super.key});
  final Uri link;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TextButton.icon(
          onPressed: () async {
            if (await openSong(link)) return;
            await Clipboard.setData(ClipboardData(text: link.toString()));
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Apple Music link copied')),
              );
            }
          },
          label: const Text('Full song on Apple Music'),
          icon: const Icon(Icons.open_in_new_rounded, size: 17),
        ),
        const Text(
          'Preview provided courtesy of iTunes',
          style: TextStyle(fontSize: 12, color: Colors.white70),
        ),
      ],
    );
  }
}
