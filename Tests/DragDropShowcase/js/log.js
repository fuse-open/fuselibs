var Observable = require("FuseJS/Observable");

var lines = Observable();
var count = 0;

function add(text) {
	count++;
	var line = count + ". " + text;
	console.log("[DND] " + line);
	lines.insertAt(0, line);
	while (lines.length > 4)
		lines.removeAt(lines.length - 1);
}

module.exports = { lines: lines, add: add };
