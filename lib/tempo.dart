import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:localpkg_flutter/localpkg.dart';
import 'package:simple_metronome/constants.dart';
import 'package:simple_metronome/main.dart';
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
  String buffer = "";

  List<int> get favorites {
    return widget.favorites.value.sorted((a, b) => a.compareTo(b));
  }

  void addNumber(int number) {
    if (buffer.length >= 4) return;

    setState(() {
      buffer += "$number";
    });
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
          Text(value.toString()).fontSize(bigFontSize),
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
          if (buffer.isNotEmpty) Text(buffer).fontSize(bufferFontSize),
          Column(
            mainAxisSize: .min,
            spacing: numberKeySpacing,
            children: [
              Row(
                mainAxisSize: .min,
                spacing: numberKeySpacing,
                children: [
                  NumberKeyWidget(number: 1, onPressed: addNumber),
                  NumberKeyWidget(number: 2, onPressed: addNumber),
                  NumberKeyWidget(number: 3, onPressed: addNumber),
                ],
              ),
              Row(
                mainAxisSize: .min,
                spacing: numberKeySpacing,
                children: [
                  NumberKeyWidget(number: 4, onPressed: addNumber),
                  NumberKeyWidget(number: 5, onPressed: addNumber),
                  NumberKeyWidget(number: 6, onPressed: addNumber),
                ],
              ),
              Row(
                mainAxisSize: .min,
                spacing: numberKeySpacing,
                children: [
                  NumberKeyWidget(number: 7, onPressed: addNumber),
                  NumberKeyWidget(number: 8, onPressed: addNumber),
                  NumberKeyWidget(number: 9, onPressed: addNumber),
                ],
              ),
              Row(
                mainAxisSize: .min,
                spacing: numberKeySpacing,
                children: [
                  NumberKeyWidget(number: 0, onPressed: addNumber),
                  KeyWidget(
                    onPressed: buffer.isEmpty ? null : () {
                      setState(() {
                        buffer = buffer.substring(0, buffer.length - 1);
                      });
                    },
                    child: Icon(Icons.backspace),
                  ),
                  KeyWidget(
                    onPressed: validateTempo(.tryParse(buffer)) ? () {
                      setState(() {
                        value = int.parse(buffer);
                        buffer = "";
                        widget.onChange(value);
                      });
                    } : null,
                    child: Icon(Icons.check),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class KeyWidget extends StatelessWidget {
  static const double size = 72;
  static const double radius = 16;

  final void Function()? onPressed;
  final Widget? child;

  const new({super.key, this.onPressed, this.child});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          padding: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radius),
          ),
        ),
        child: Center(
          child: child,
        ),
      ),
    );
  }
}

class NumberKeyWidget extends KeyWidget {
  final int number;

  new({super.key, required this.number, void Function(int number)? onPressed}) : super(child: Text(number.toString()), onPressed: onPressed != null ? () => onPressed(number) : null);
}
