var Observable = require("FuseJS/Observable");
var log = require("./log");

var palette = ["#f97316", "#22c55e", "#3b82f6", "#a855f7", "#ef4444", "#14b8a6", "#eab308", "#ec4899"];
var names = ["Sneakers", "Backpack", "Headphones", "Water bottle", "Sunglasses", "Notebook", "Desk lamp",
	"Coffee beans", "Rain jacket", "Phone case", "Yoga mat", "Plant pot", "Speaker", "Watch",
	"Scarf", "Mug", "Keyboard", "Mouse", "Charger", "Wallet"];

var cartAccepts = Observable(true);
var products = names.map(function(name, i) {
	var p = { id: i + 1, name: name, price: 5 + ((i * 7) % 40), color: palette[i % palette.length], soldOut: i % 5 === 3 };
	p.dragStarted = function() {
		cartAccepts.value = !p.soldOut;
	};
	return p;
});

function product(id) {
	for (var i = 0; i < products.length; i++)
		if (products[i].id === id)
			return products[i];
	return null;
}

var lines = Observable();
var wishlist = Observable();
var discount = Observable(0);

var cartItems = Observable(0);
var total = Observable("0.00");

function refresh() {
	var count = 0, sum = 0;
	lines.forEach(function(l) { count += l.qty.value; sum += l.qty.value * l.product.price; });
	cartItems.value = count;
	total.value = (sum * (1 - discount.value)).toFixed(2);
}

function addToCart(args) {
	var p = product(args.data);
	if (!p) {
		log.add("Cart: no product for data " + args.data);
		return;
	}
	var line = null;
	lines.forEach(function(l) { if (l.product === p) line = l; });
	if (line)
		line.qty.value++;
	else
		lines.add({ product: p, name: p.name, qty: Observable(1) });
	refresh();
	log.add("Added " + p.name + " to cart (source " + (args.source && args.source.name) + ")");
}

function addToWishlist(args) {
	var p = product(args.data);
	if (!p)
		return;
	if (wishlist.toArray().indexOf(p.name) >= 0) {
		log.add(p.name + " is already on the wishlist");
		return;
	}
	wishlist.add(p.name);
	log.add("Wishlisted " + p.name);
}

function applyCoupon(args) {
	if (args.data === null || args.data === undefined || args.data === "") {
		log.add("Coupon already used (data was moved)");
		return;
	}
	discount.value = 0.1;
	refresh();
	log.add("Applied coupon " + args.data + ": 10% off");
}

function clearCart() {
	lines.clear();
	discount.value = 0;
	refresh();
	log.add("Cart cleared");
}

module.exports = {
	products: products,
	cartItems: cartItems,
	total: total,
	wishCount: wishlist.count(),
	discounted: discount.map(function(d) { return d > 0; }),
	cartAccepts: cartAccepts,
	addToCart: addToCart,
	addToWishlist: addToWishlist,
	applyCoupon: applyCoupon,
	clearCart: clearCart,
	couponCode: "SAVE10"
};
