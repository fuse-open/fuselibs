var Observable = require("FuseJS/Observable");
var tab = Observable("photo");
function counter() {
	var n = { tap: 0, dbl: 0, click: 0, hold: 0 };
	var text = Observable("");
	function show() { text.value = "tap " + n.tap + "   double " + n.dbl + "   click " + n.click + "   long " + n.hold; }
	function add(k) { return function() { n[k]++; show(); }; }
	show();
	return { text: text, tap: add("tap"), dbl: add("dbl"), click: add("click"), hold: add("hold"),
		clear: function() { n.tap = n.dbl = n.click = n.hold = 0; show(); } };
}
var a = counter(), b = counter(), amount = Observable(5);
module.exports = {
	tab: tab, a: a, b: b, amount: amount,
	more: function() { amount.value++; }, less: function() { amount.value = Math.max(0, amount.value - 1); },
	clear: function() { a.clear(); b.clear(); amount.value = 5; },
	toPhoto: function() { tab.value = "photo"; }, toList: function() { tab.value = "list"; },
	toFree: function() { tab.value = "free"; }, toTaps: function() { tab.value = "taps"; }, toGl: function() { tab.value = "gl"; }
};
