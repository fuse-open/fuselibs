var Observable = require("FuseJS/Observable");
var log = require("./log");

var scenario = Observable("board");

var names = [
	["board", "Board"],
	["shop", "Shop"],
	["inbox", "Inbox"],
	["sorter", "Sorter"],
	["physics", "Physics"],
	["reorder", "Reorder"]
];

var scenarios = names.map(function(n) {
	return {
		label: n[1],
		active: scenario.map(function(s) { return s === n[0]; }),
		pick: function() {
			scenario.value = n[0];
			log.add("Opened " + n[1]);
		}
	};
});

module.exports = {
	scenario: scenario,
	scenarios: scenarios,
	log: log.lines
};
