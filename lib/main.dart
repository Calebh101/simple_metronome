import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_soloud/flutter_soloud.dart';
import 'package:localpkg_flutter/localpkg.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simple_metronome/constants.dart';
import 'package:simple_metronome/settings.dart';
import 'package:simple_metronome/tempo.dart';
import 'package:simple_metronome/ticker.dart';

bool validateTempo(int? value) {
  if (value == null) return false;
  return value >= minTempo && value <= maxTempo;
}

late final SharedPreferences prefs;
late final AudioSource silence;

AudioSource? beatSound;
AudioSource? measureSound;

Future<void> loadAudio(String? beatName, String? measureName, {String extension = "wav"}) async {
  debugPrint("Loading assets $beatName and $measureName...");

  if (beatName != null) {
    if (!soundOptions.keys.contains(beatName)) beatName = beatSoundDefault;
    final oldBeat = beatSound;
    beatSound = await SoLoud.instance.loadAsset('assets/sounds/$beatName.$extension');
    if (oldBeat != null) await SoLoud.instance.disposeSource(oldBeat);
  } else {
    beatSound = null;
  }

  if (measureName != null) {
    if (!soundOptions.keys.contains(measureName)) measureName = measureSoundDefault;
    final oldMeasure = measureSound;
    measureSound = await SoLoud.instance.loadAsset('assets/sounds/$measureName.$extension');
    if (oldMeasure != null) await SoLoud.instance.disposeSource(oldMeasure);
  } else {
    measureSound = null;
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  prefs = await .getInstance();
  await SoLoud.instance.init(bufferSize: 512);

  silence = await SoLoud.instance.loadAsset('assets/sounds/silence.wav');
  SoLoud.instance.play(silence, looping: true, volume: 0.01);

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
  final top = SettingsObjectDefault<int, int>("sigTop", prefs, 4);
  final bottom = SettingsObjectDefault<int, int>("sigBottom", prefs, 4);
  final tempo = SettingsObjectDefault<int, int>("tempo", prefs, 120);
  final mute = SettingsObjectDefault<bool, bool>("mute", prefs, false);

  final beatSoundId = SettingsObject<String, String>("beatSound", prefs);
  final measureSoundId = SettingsObject<String, String>("measureSound", prefs);

  final favorites = SettingsObjectDefault<List<int>, List>(
    "favoriteTempos", prefs, [],
    encoder: (value) => value.mapToList((x) => x.toString()),
    decoder: (value) => value?.mapToList((x) => .parse(x)),
  );

  final accents = SettingsObjectDefault<List<int>, List>(
    "accents", prefs, [1],
    encoder: (value) => value.mapToList((x) => x.toString()),
    decoder: (value) => value?.mapToList((x) => .parse(x)),
  );

  late final Ticker ticker;

  bool busy = false;
  int beat = 0; // Ranges from 1 to the value of top (inclusive)

  int get intervalUs => (60 / tempo.value * 4 / bottom.value * 1000000).round();

  void addTempo(int amount) {
    setState(() {
      tempo.set((tempo.value + amount).clamp(minTempo, maxTempo));
      setInterval();
    });
  }

  void onTick() {
    if (!mute.value) {
      sound();
    }

    setState(() {
      if (++beat > top.value) {
        beat = 1;
      }
    });
  }

  void sound() {
    final next = beat + 1 > top.value ? 1 : beat + 1;
    final sound = accents.value.contains(next) ? measureSound : beatSound;

    if (sound != null) {
      SoLoud.instance.play(sound);
    }
  }

  void setInterval([int? interval]) {
    interval ??= intervalUs;
    debugPrint("Sending interval of $interval from tempo of ${tempo.value} / ${bottom.value} to ticker");

    if (!ticker.onIntervalChange(interval)) {
      debugPrint("Couldn't set interval :(");
    }
  }

  void start() async {
    debugPrint("Starting ticker of type ${ticker.runtimeType}...");

    await ticker.start();
    ticker.listen(onTick);
    await ticker.ready.future;

    debugPrint("Ticker is ready!");
    setInterval();
    await loadAudio(beatSoundId.value, measureSoundId.value);
  }

  @override
  void initState() {
    ticker = kIsWeb ? StopwatchTicker() : IsolateTicker();
    super.initState();
    start();
  }

  @override
  void dispose() {
    ticker.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          child: Column(
            spacing: padding,
            mainAxisSize: .min,
            children: [
              Column(
                mainAxisSize: .min,
                children: [
                  TimeSignatureElement(value: top.value, onChange: (x) async {
                    if (accents.value.isNotEmpty) {
                      final all = List<int>.from(accents.value);

                      for (final accent in accents.value) {
                        if (accent > x) {
                          all.remove(accent);
                        }
                      }

                      accents.set(all.isEmpty ? accents.defaultValue : all);
                    }

                    setState(() {
                      top.set(x);
                    });
                  }),
                  TimeSignatureElement(value: bottom.value, onChange: (x) {
                    bottom.set(x);
                    setInterval();
                    setState(() {});
                  }),
                ],
              ),
              Row(
                mainAxisSize: .min,
                children: [
                  Column(
                    mainAxisSize: .min,
                    children: [
                      IconButton(
                        onPressed: () async {
                          final f = favorites.value;

                          if (f.contains(tempo.value)) {
                            f.remove(tempo.value);
                          } else {
                            f.add(tempo.value);
                          }

                          await favorites.sync();
                          setState(() {});
                        },
                        icon: Icon(favorites.value.contains(tempo.value) ? Icons.star_rounded : Icons.star_border_rounded),
                        iconSize: iconSize,
                      ),
                      IconButton(
                        onPressed: () async {
                          await showDialog(context: context, builder: (context) {
                            return AlertDialog(
                              title: Text("Tempo"),
                              content: TempoPage(value: tempo.value, favorites: favorites, onChange: (x) {
                                setState(() {
                                  tempo.set(x);
                                  setInterval();
                                });
                              }),
                            );
                          });
                        },
                        icon: Icon(Icons.more_vert),
                        iconSize: iconSize,
                      ),
                    ],
                  ),
                  Text(tempo.value.toString()).fontSize(64),
                  Column(
                    mainAxisSize: .min,
                    children: [
                      IconButton(onPressed: tempo.value >= maxTempo ? null : () {
                        addTempo(tempoInterval);
                      }, icon: Icon(Icons.add), onLongPress: tempo.value >= maxTempo ? null : () async {
                        addTempo(largeTempoInterval);
                      }, iconSize: iconSize),
                      IconButton(onPressed: tempo.value <= minTempo ? null : () {
                        addTempo(-tempoInterval);
                      }, onLongPress: tempo.value <= minTempo ? null : () {
                        addTempo(-largeTempoInterval);
                      }, icon: Icon(Icons.remove), iconSize: iconSize),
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
                    special: accents.value.contains(b),
                    onTap: () async {
                      if (accents.value.contains(b)) {
                        accents.value.remove(b);
                      } else {
                        accents.value.add(b);
                      }

                      await accents.sync();
                      setState(() {});
                    },
                  );
                }),
              ),
              Row(
                mainAxisSize: .min,
                children: [
                  DropdownButton<String?>(items: [
                    .new(child: Text("Silent"), value: null),
                    ...soundOptions.mapToList((id, name) {
                      return .new(child: Text(name), value: id);
                    }),
                  ], value: beatSoundId.value, onChanged: (id) async {
                    if (busy) return;
                    busy = true;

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

                    busy = false;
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
                  DropdownButton<String?>(items: [
                    .new(child: Text("Silent"), value: null),
                    ...soundOptions.mapToList((id, name) {
                      return .new(child: Text(name), value: id);
                    }),
                    .new(child: Text("Same as beat"), value: "1"),
                  ], value: measureSoundId.value, onChanged: (id) async {
                    if (busy) return;
                    busy = true;

                    if (id == "1") { // sync
                      id = beatSoundId.value;
                    }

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

                    busy = false;
                  }),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class BeatCircle extends StatelessWidget {
  final double? width;
  final double? height;

  final bool filled;
  final bool special;

  final void Function()? onTap;

  const new({super.key, this.width, this.height, this.filled = false, this.special = false, this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colorScheme;
    final color = special ? scheme.tertiary : scheme.primary;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: filled ? color : null,
          shape: .circle,
          border: .all(color: color, width: 4),
        ),
      ),
    );
  }
}

class TimeSignatureElement extends StatelessWidget {
  final int value;
  final void Function(int value) onChange;

  const new({super.key, required this.value, required this.onChange});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: .min,
      children: [
        IconButton(onPressed: value <= minTimeSig ? null : () {
          onChange(value - 1);
        }, icon: Icon(Icons.remove), iconSize: fontSize),
        Text(value.toString()).fontSize(fontSize),
        IconButton(onPressed: value >= maxTimeSig ? null : () {
          onChange(value + 1);
        }, icon: Icon(Icons.add), iconSize: fontSize),
      ],
    );
  }
}
