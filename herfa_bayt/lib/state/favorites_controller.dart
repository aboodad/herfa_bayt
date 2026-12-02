import 'package:flutter/foundation.dart';

import '../data/repositories/repos.dart';

/// معرفات المنتجات المفضلة للمستخدم الحالي، محملة مرة واحدة ومحدثة فورًا عند الضغط.
/// التحديث "متفائل": يتغير القلب فورًا ثم يُحفظ في الخادم، ويُعاد إن فشل الحفظ.
/// مرتبط بـ: زر القلب في ProductCard وصفحة المنتج، شاشة المفضلة.
class FavoritesController extends ChangeNotifier {
  Set<String> _ids = {};
  bool contains(String productId) => _ids.contains(productId);

  Future<void> load() async {
    try {
      _ids = await Repos.customer.favoriteIds();
      notifyListeners();
    } catch (_) {}
  }

  void clear() {
    _ids = {};
    notifyListeners();
  }

  Future<void> toggle(String productId) async {
    final value = !_ids.contains(productId);
    value ? _ids.add(productId) : _ids.remove(productId);
    notifyListeners();
    try {
      await Repos.customer.setFavorite(productId, value);
    } catch (_) {
      value ? _ids.remove(productId) : _ids.add(productId);
      notifyListeners();
    }
  }
}
