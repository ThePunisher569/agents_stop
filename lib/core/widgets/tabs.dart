import 'package:material_ui/material_ui.dart';

import '../theme.dart';

class JournalTabs extends StatelessWidget {
  const JournalTabs({
    super.key,
    required this.labels,
    required this.icons,
    required this.selected,
    required this.onSelect,
  });
  final List<String> labels;
  final List<IconData> icons;
  final int selected;
  final ValueChanged<int> onSelect;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(5),
    decoration: BoxDecoration(
      color: context.card,
      border: Border.all(color: context.line),
      borderRadius: radius,
    ),
    child: Row(
      children: [
        for (int i = 0; i < labels.length; i++)
          Expanded(
            child: Semantics(
              selected: selected == i,
              child: TextButton.icon(
                onPressed: () => onSelect(i),
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 50),
                  backgroundColor: selected == i
                      ? context.selected
                      : Colors.transparent,
                  foregroundColor: selected == i ? white : context.accent,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 11,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(11),
                  ),
                ),
                icon: Icon(icons[i], size: 17),
                label: Text(
                  labels[i],
                  textAlign: TextAlign.center,
                  style: label(14, weight: FontWeight.w700),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}
