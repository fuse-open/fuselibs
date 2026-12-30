var log = require("./log");

function pos(args) {
	return Math.round(args.position[0]) + "," + Math.round(args.position[1]);
}

module.exports = {
	entered: function() { log.add("Ball entered the magnet field"); },
	exited: function() { log.add("Ball left the magnet field"); },
	puckEnded: function(args) { log.add("Puck released at " + pos(args) + ", low friction keeps it sliding"); },
	knobEnded: function(args) { log.add("Slider released at x " + Math.round(args.position[0])); },
	bobStarted: function() { log.add("Pulling the spring"); }
};
