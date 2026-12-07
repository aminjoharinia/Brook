class Product {
  const Product(this.id, this.name, this.price, this.emoji);
  final String id;
  final String name;
  final double price;
  final String emoji;
}

class CartLine {
  const CartLine(this.product, this.quantity);
  final Product product;
  final int quantity;

  double get total => product.price * quantity;
}
