import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:localpkg_flutter/localpkg.dart';
import 'package:simple_metronome/settings.dart';

class TempoPage extends StatefulWidget {
  final int value;
  final SettingsObjectDefault<List<int>, dynamic> favorites;
  final void Function(int value) onChange;

  const new({super.key, required this.value, required this.favorites, required this.onChange});

  @override
  State<TempoPage> createState() => _TempoPageState();
}

class _TempoPageState extends State<TempoPage> {
  static const double iconSize = 36;

  late int value;

  List<int> get favorites {
    return widget.favorites.value.sorted((a, b) => a.compareTo(b));
  }

  @override
  void initState() {
    value = widget.value;
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: .min,
        children: [
          Text(value.toString()).fontSize(48),
          Row(
            mainAxisSize: .min,
            children: [
              IconButton(
                onPressed: () async {
                  if (favorites.contains(value)) {
                    widget.favorites.value.remove(value);
                  } else {
                    widget.favorites.value.add(value);
                  }

                  await widget.favorites.sync();
                  setState(() {});
                },
                icon: Icon(favorites.contains(value) ? Icons.star_rounded : Icons.star_border_rounded),
                iconSize: iconSize,
              ),
              DropdownButton<int>(items: [
                ...favorites,
                if (!favorites.contains(value)) value,
              ].mapToList((value) {
                return .new(child: Text(value.toString()), value: value);
              }), onChanged: (x) {
                if (x == null) return;
                widget.onChange(x);

                setState(() {
                  value = x;
                });
              }, value: value),
            ],
          ),
        ],
      ),
    );
  }
}