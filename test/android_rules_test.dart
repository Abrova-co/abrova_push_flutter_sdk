import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The rules an app's Android release build (R8) gets from this plugin.
void main() {
  final rules = File('android/proguard-rules.pro').readAsStringSync();

  test('no rule keeps every class of the app', () {
    // "-keep class * {" kept Flutter's own code for a Google Play feature most apps don't have: the release build
    // of a new app stopped with "Missing class com.google.android.play.core...".
    expect(RegExp(r'^-keep(names)? class \* ', multiLine: true).hasMatch(rules), isFalse);
  });

  test('the fields Gson reads by name are kept', () {
    expect(rules, contains(RegExp(r'-keepclassmembers class \* \{\s*@com\.google\.gson\.annotations\.SerializedName <fields>;')));
  });

  test('the connection library is kept', () => expect(rules, contains('-keep class org.eclipse.paho.** { *; }')));
}
