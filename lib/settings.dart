import 'package:shared_preferences/shared_preferences.dart';

class SettingsObject<T, R> {
  final SharedPreferences prefs;
  final String key;

  final R Function(T value)? encoder;
  final T? Function(R? value)? decoder;

  T? _value;

  new(this.key, this.prefs, {this.encoder, this.decoder}) {
    refresh();
  }

  T? get value {
    return _value;
  }

  Future<bool> set(T? value) {
    _value = value;
    final v = value != null ? encode(value) : null;

    return switch (v) {
      bool x => prefs.setBool(key, x),
      int x => prefs.setInt(key, x),
      double x => prefs.setDouble(key, x),
      String x => prefs.setString(key, x),
      List x => prefs.setStringList(key, x.cast<String>()),
      null => prefs.remove(key),
      _ => throw UnimplementedError("Invalid type: ${v.runtimeType} (from ${value.runtimeType})\nExpected bool, int, double, String, or List<String>."),
    };
  }

  Future<bool> delete() {
    return prefs.remove(key);
  }

  Future<bool> sync() {
    return switch (_value) {
      T x => set(x),
      _ => delete(),
    };
  }

  void refresh() {
    _value = decode(prefs.get(key) as R?);
  }

  R encode(T value) {
    return (encoder?.call(value) ?? value) as R;
  }

  T? decode(R? value) {
    return (decoder?.call(value) ?? value) as T?;
  }
}

class SettingsObjectDefault<T, R> extends SettingsObject<T, R> {
  final T defaultValue;

  new(super.key, super.prefs, this.defaultValue, {super.encoder, super.decoder}) {
    refresh();
  }

  @override
  T get value {
    return super.value ?? defaultValue;
  }

  @override
  T decode(R? value) {
    return super.decode(value) ?? defaultValue;
  }
}
