import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/services/wishlist_service.dart';
import '../../domain/entities/wishlist_item.dart';
import 'wishlist_state.dart';

class WishlistCubit extends Cubit<WishlistState> {
  final WishlistService _wishlistService;

  WishlistCubit(this._wishlistService)
      : super(WishlistState(items: _wishlistService.getWishlist()));

  Future<void> toggleWishlist(WishlistItem item) async {
    final current = List<WishlistItem>.from(state.items);
    final existingIndex = current.indexWhere(
      (existing) => existing.id == item.id && existing.type == item.type,
    );
    if (existingIndex >= 0) {
      current.removeAt(existingIndex);
    } else {
      current.insert(0, item);
    }
    emit(WishlistState(items: current));
    await _wishlistService.saveWishlist(current);
  }

  Future<void> removeFromWishlist(
    int id, {
    WishlistMediaType type = WishlistMediaType.movie,
  }) async {
    final current = state.items
        .where((item) => !(item.id == id && item.type == type))
        .toList();
    emit(WishlistState(items: current));
    await _wishlistService.saveWishlist(current);
  }

  Future<void> clearWishlist() async {
    emit(const WishlistState(items: []));
    await _wishlistService.saveWishlist(const []);
  }
}
