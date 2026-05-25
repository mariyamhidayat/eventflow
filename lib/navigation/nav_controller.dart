import 'package:flutter/material.dart';

class NavController extends ChangeNotifier {
  int _selectedIndex = 0;

  int get selectedIndex => _selectedIndex;

  void changeTab(int index) {
    if (_selectedIndex != index) {
      _selectedIndex = index;
      notifyListeners();
    }
  }

  /// Call after login so the home/dashboard tab is always shown.
  void resetToHome() {
    _selectedIndex = 0;
    notifyListeners();
  }
}
