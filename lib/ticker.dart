import 'dart:async';
import 'dart:isolate';
import 'dart:math';

import 'package:flutter/foundation.dart';

sealed class Ticker {
  final StreamController<void> controller = .broadcast();

  @nonVirtual
  void beat() {
    controller.sink.add(null);
  }

  @nonVirtual
  void listen(void Function() onBeat) {
    controller.stream.listen((_) {
      onBeat();
    });
  }

  void start();
  void stop();
  void onIntervalChange(int us);
}

final class StopwatchTicker extends Ticker {
  final stopwatch = Stopwatch();
  Timer? timer;

  int next = 0;
  int interval = 500000; // us

  @override
  void start() {
    stopwatch.start();

    void tick() {
      next += interval;
      timer = .new(.new(microseconds: max(0, next - stopwatch.elapsedMicroseconds)), tick);
      beat();
    }

    tick();
  }

  @override
  void onIntervalChange(int us) {
    interval = us;
  }

  @override
  void stop() {
    stopwatch.stop();
    timer?.cancel();
  }
}

final class IsolateTicker extends Ticker {
  final fromTicker = ReceivePort();

  Isolate? isolate;
  SendPort? toTicker;

  @override
  void start() async {
    isolate = await .spawn(tickerIsolate, fromTicker.sendPort);

    fromTicker.listen((data) {
      if (data is SendPort) {
        debugPrint("Received handshake");
        toTicker = data;
      } else {
        beat();
      }
    });
  }

  @override
  void stop() {
    toTicker?.send("stop");
    isolate?.kill();
    fromTicker.close();
  }

  @override
  void onIntervalChange(int us) {
    toTicker?.send(us);
  }
}

void tickerIsolate(SendPort send) {
  final receive = ReceivePort();
  send.send(receive.sendPort);

  final stopwatch = Stopwatch()..start();
  Timer? timer;

  int next = 0;
  int interval = 500000; // us

  void tick() {
    send.send(null);
    next += interval;
    timer = .new(.new(microseconds: max(0, next - stopwatch.elapsedMicroseconds)), tick);
  }

  receive.listen((data) {
    if (data is int) {
      interval = data;
    } else if (data == "stop") {
      timer?.cancel();
      receive.close();
    }
  });

  tick();
}
