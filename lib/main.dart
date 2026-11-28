import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_soloud/flutter_soloud.dart';
import 'package:localpkg_flutter/localpkg.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simple_metronome/settings.dart';

final Map<String, String> beatSoundOptions = {
  "click": "Drumstick click",
};

final Map<String, String> measureSoundOptions = {
  "snare": "Snare drum",
};

late final SharedPreferences prefs;

late AudioSource beatSound;
late AudioSource measureSound;

Future<void> loadAudio(String beatName, String measureName, {String extension = "wav"}) async {
  if (!beatSoundOptions.keys.contains(beatName)) beatName = beatSoundOptions.keys.first;
  if (!measureSoundOptions.keys.contains(measureName)) measureName = measureSoundOptions.keys.first;

  beatSound = await SoLoud.instance.loadAsset('assets/sounds/beat/$beatName.$extension');
  measureSound = await SoLoud.instance.loadAsset('assets/sounds/measure/$measureName.$extension');
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  prefs = await .getInstance();

  await SoLoud.instance.init(bufferSize: 512);
  await loadAudio("click", "snare");

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: "Simple Metronome",
      theme: .light(),
      darkTheme: .dark(),
      home: HomePage(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class HomePage extends StatefulWidget {
  const new({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const double padding = 12;
  static const double circleSize = 36;
  static const double iconSize = 36;

  static const int minTempo = 10;
  static const int maxTempo = 1000;
  static const int tempoInterval = 10;

  final top = SettingsObjectDefault<int, int>("sigTop", prefs, 4);
  final bottom = SettingsObjectDefault<int, int>("sigBottom", prefs, 4);
  final tempo = SettingsObjectDefault<int, int>("tempo", prefs, 120);
  final mute = SettingsObjectDefault<bool, bool>("mute", prefs, false);

  final beatSoundId = SettingsObjectDefault<String, String>("beatSound", prefs, beatSoundOptions.keys.first);
  final measureSoundId = SettingsObjectDefault<String, String>("measureSound", prefs, measureSoundOptions.keys.first);

  final favorites = SettingsObjectDefault<List<int>, List<String>>(
    "favoriteTempos", prefs, [],
    encoder: (value) => value.mapToList((x) => x.toString()),
    decoder: (value) => value?.mapToList((x) => .parse(x)),
  );

  final stopwatch = Stopwatch();

  Timer? timer;

  int nextBeatUs = 0;
  int beat = 0; // Ranges from 1 to the value of top (inclusive)

  void trigger() {
    if (!mute.value) {
      sound();
    }

    setState(() {
      if (++beat > top.value) {
        beat = 1;
      }
    });

    debugPrint("Beat: $beat/${top.value}");
    nextBeatUs += (60 / tempo.value * 1000000).round();

    final wait = nextBeatUs - stopwatch.elapsedMicroseconds;
    timer = .new(.new(microseconds: max(0, wait)), trigger);
  }

  void sound() {
    final next = beat + 1 > top.value ? 1 : beat + 1;
    SoLoud.instance.play(next == 1 ? measureSound : beatSound);
  }

  @override
  void initState() {
    stopwatch.start();
    trigger();
    super.initState();
  }

  @override
  void dispose() {
    timer?.cancel();
    stopwatch.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          spacing: padding,
          mainAxisSize: .min,
          children: [
            Column(
              mainAxisSize: .min,
              children: [
                TimeSignatureElement(value: top.value, onChange: (x) {
                  setState(() {
                    top.set(x);
                  });
                }),
                TimeSignatureElement(value: bottom.value, onChange: (x) {
                  setState(() {
                    bottom.set(x);
                  });
                }),
              ],
            ),
            Row(
              mainAxisSize: .min,
              children: [
                Column(
                  mainAxisSize: .min,
                  children: [
                    IconButton(onPressed: () {}, icon: Icon(Icons.more_vert)),
                    IconButton(onPressed: () async {
                      final f = favorites.value;

                      if (f.contains(tempo.value)) {
                        f.remove(tempo.value);
                      } else {
                        f.add(tempo.value);
                      }

                      await favorites.sync();
                      setState(() {});
                    }, icon: Icon(favorites.value.contains(tempo.value) ? Icons.star_rounded : Icons.star_border_rounded)),
                  ],
                ),
                Text(tempo.value.toString()).fontSize(64),
                Column(
                  mainAxisSize: .min,
                  children: [
                    IconButton(onPressed: tempo.value >= maxTempo ? null : () async {
                      tempo.set(tempo.value + tempoInterval);
                      if (tempo.value > maxTempo) tempo.set(maxTempo);
                      setState(() {});
                    }, icon: Icon(Icons.add)),
                    IconButton(onPressed: tempo.value <= minTempo ? null : () {
                      tempo.set(tempo.value - tempoInterval);
                      if (tempo.value < minTempo) tempo.set(minTempo);
                      setState(() {});
                    }, icon: Icon(Icons.remove)),
                  ],
                ),
              ],
            ),
            Wrap(
              spacing: padding,
              runSpacing: padding,
              children: .generate(top.value, (i) {
                final b = i + 1; // 1-based beat

                return BeatCircle(
                  width: circleSize,
                  height: circleSize,
                  filled: beat == b,
                );
              }),
            ),
            Row(
              mainAxisSize: .min,
              children: [
                DropdownButton<String>(items: beatSoundOptions.mapToList((id, name) {
                  return .new(child: Text(name), value: id);
                }), value: beatSoundOptions.keys.first, onChanged: (id) async {
                  id ??= beatSoundOptions.keys.first;
                  beatSoundId.set(id);
                  final changeMute = mute.value == false;

                  if (changeMute) {
                    setState(() {
                      mute.set(true);
                    });
                  }

                  await loadAudio(id, measureSoundId.value);

                  setState(() {
                    if (changeMute) {
                      mute.set(false);
                    }
                  });
                }),
                IconButton(
                  onPressed: () {
                    setState(() {
                      mute.set(!mute.value);
                    });
                  },
                  icon: Icon(mute.value ? Icons.volume_off : Icons.volume_up),
                  iconSize: iconSize,
                ),
                DropdownButton<String>(items: measureSoundOptions.mapToList((id, name) {
                  return .new(child: Text(name), value: id);
                }), value: measureSoundOptions.keys.first, onChanged: (id) async {
                  id ??= measureSoundOptions.keys.first;
                  measureSoundId.set(id);
                  final changeMute = mute.value == false;

                  if (changeMute) {
                    setState(() {
                      mute.set(true);
                    });
                  }

                  await loadAudio(beatSoundId.value, id);

                  setState(() {
                    if (changeMute) {
                      mute.set(false);
                    }
                  });
                }),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class BeatCircle extends StatelessWidget {
  final double? width;
  final double? height;
  final bool filled;

  const new({super.key, this.width, this.height, required this.filled});

  @override
  Widget build(BuildContext context) {
    final color = context.theme.colorScheme.primary;

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: filled ? color : null,
        shape: .circle,
        border: .all(color: color, width: 4),
      ),
    );
  }
}

class TimeSignatureElement extends StatelessWidget {
  static const int min = 1;
  static const int max = 64;

  static const double fontSize = 36;

  final int value;
  final void Function(int value) onChange;

  const new({super.key, required this.value, required this.onChange});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: .min,
      children: [
        IconButton(onPressed: value <= min ? null : () {
          onChange(value - 1);
        }, icon: Icon(Icons.remove), iconSize: fontSize),
        Text(value.toString()).fontSize(fontSize),
        IconButton(onPressed: value >= max ? null : () {
          onChange(value + 1);
        }, icon: Icon(Icons.add), iconSize: fontSize),
      ],
    );
  }
}
