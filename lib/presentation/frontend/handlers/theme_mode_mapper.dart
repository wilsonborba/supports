import 'package:flutter/material.dart';

import '../../../domain/models/user_profile.dart';

/// Maps pure-Dart [UserThemePreference] to Flutter [ThemeMode].
ThemeMode mapUserThemePreference(UserThemePreference? preference) {
  switch (preference ?? UserThemePreference.system) {
    case UserThemePreference.light:
      return ThemeMode.light;
    case UserThemePreference.dark:
      return ThemeMode.dark;
    case UserThemePreference.system:
      return ThemeMode.system;
  }
}
