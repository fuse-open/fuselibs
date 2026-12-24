var Observable = require("FuseJS/Observable");
var log = require("./log");

var placed = Observable(0);
var hideCircleSlot = Observable(false);
var fittedNames = {};

function fitted(name) {
	return function() {
		if (fittedNames[name]) {
			log.add(name + " is already in its slot");
			return;
		}
		fittedNames[name] = true;
		placed.value++;
		log.add(name + " fits (" + placed.value + " placed)");
	};
}

module.exports = {
	placed: placed,
	hideCircleSlot: hideCircleSlot,
	circleIn: fitted("Circle"),
	squareIn: fitted("Square"),
	diamondIn: fitted("Diamond"),
	barIn: fitted("Bar"),
	reset: function() { fittedNames = {}; placed.value = 0; log.add("Pieces reset"); },
	solving: function() { log.add("Solve: Drop actions for all four pieces"); }
};
