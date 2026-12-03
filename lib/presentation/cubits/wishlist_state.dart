import 'package:equatable/equatable.dart';
import '../../domain/entities/wishlist_item.dart';

class WishlistState extends Equatable {
  final List<WishlistItem> items;

  const WishlistState({this.items = const []});

  bool isWishlisted(
    int id, {
    WishlistMediaType type = WishlistMediaType.movie,
  }) =>
      items.any((item) => item.id == id && item.type == type);

  @override
  List<Object?> get props => [items];
}
