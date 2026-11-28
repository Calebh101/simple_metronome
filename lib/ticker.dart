import 'dart:async';
import 'dart:isolate';
import 'dart:math';

void ticker(SendPort send) {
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