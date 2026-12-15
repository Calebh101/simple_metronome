import 'dart:async';
import 'dart:isolate';
import 'dart:math';

import 'package:flutter/foundation.dart';

sealed class Ticker {
  final StreamController<void> controller = .broadcast();
  final Completer<void> ready = .new();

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

  FutureOr<void> start();
  FutureOr<void> stop();
  bool onIntervalChange(int us);
}

final class StopwatchTicker extends Ticker {
  final stopwatch = Stopwatch();
  Timer? timer;

  int next = 0;
  int interval = 500000; // us

  @override
  FutureOr<void> start() {
    stopwatch.start();

    void tick() {
      next += interval;
      timer = .new(.new(microseconds: max(0, next - stopwatch.elapsedMicroseconds)), tick);
      beat();
    }

    ready.complete();
    tick();
  }

  @override
  bool onIntervalChange(int us) {
    interval = us;
    return true;
  }

  @override
  FutureOr<void> stop() {
    stopwatch.stop();
    timer?.cancel();
  }
}

final class IsolateTicker extends Ticker {
  final fromTicker = ReceivePort();

  Isolate? isolate;
  SendPort? toTicker;

  @override
  FutureOr<void> start() async {
    isolate = await .spawn(tickerIsolate, fromTicker.sendPort);

    fromTicker.listen((data) {
      if (data is SendPort) {
        debugPrint("Received handshake");
        toTicker = data;
        ready.complete();
      } else {
        beat();
      }
    });

    debugPrint("Isolate ticker started!");
  }

  @override
  void stop() {
    toTicker?.send("stop");
    isolate?.kill();
    fromTicker.close();
  }

  @override
  bool onIntervalChange(int us) {
    if (toTicker == null) return false;
    toTicker?.send(us);
    return true;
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
      debugPrint("Received interval of $data");
      interval = data;
    } else if (data == "stop") {
      timer?.cancel();
      receive.close();
    }
  });

  tick();
}
