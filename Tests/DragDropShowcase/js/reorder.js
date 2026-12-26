var Observable = require("FuseJS/Observable");
var log = require("./log");

var titles = ["Buy milk", "Call Ana", "Pay rent", "Book flights", "Water the plants", "Reply to Budi",
	"Fix the bike", "Renew passport", "Plan the trip", "Clean the desk", "Send the invoice", "Read a chapter",
	"Back up photos", "Order a gift", "Walk the dog", "Update the CV", "Return the book", "Bake bread",
	"Call the bank", "Stretch for 10 minutes"];

var tasks = Observable();
for (var i = 0; i < 200; i++)
	tasks.add({ id: "t" + i, title: i < titles.length ? titles[i] : "Task " + (i + 1) });

var colors = ["#ef4444", "#f97316", "#eab308", "#22c55e", "#14b8a6", "#3b82f6", "#6366f1", "#a855f7",
	"#ec4899", "#64748b", "#84cc16", "#06b6d4", "#f43f5e", "#8b5cf6", "#10b981"];
var tiles = Observable();
colors.forEach(function(c, i) { tiles.add({ id: "p" + i, label: "" + (i + 1), color: c, width: i % 4 == 1 ? 224 : 108 }); });

var days = Observable();
["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun", "Mon 2", "Tue 2", "Wed 2", "Thu 2", "Fri 2"].forEach(function(d, i) {
	days.add({ id: "d" + i, label: d, color: colors[i % colors.length] });
});

var columns = [];
function makeColumn(key, name, cards, limit) {
	var list = Observable();
	cards.forEach(function(c, i) { list.add({ id: key + i, title: c[0], tag: c[1] }); });
	var column = { key: key, name: name, cards: list,
		count: list.count().map(function(n) { return limit ? n + "/" + limit : "" + n; }),
		hasRoom: list.count().map(function(n) { return !limit || n < limit; }) };
	columns.push(column);
	return column;
}
makeColumn("todo", "To do", [["Write release notes", "docs"], ["Fix login crash", "bug"], ["Design onboarding", "design"],
	["Update app icon", "design"], ["Translate settings", "i18n"], ["Profile list scrolling", "perf"],
	["Dark mode colors", "design"], ["Offline banner", "feature"], ["Clean up analytics", "chore"]]);
makeColumn("doing", "Doing", [["Payment screen", "feature"], ["Image cache", "perf"], ["Search filters", "feature"]], 4);
makeColumn("review", "Review", [["Share sheet", "feature"]]);
makeColumn("done", "Done", []);

function findColumn(key) {
	for (var i = 0; i < columns.length; i++)
		if (columns[i].key === key)
			return columns[i];
	return null;
}

function moveCard(args) {
	var from = findColumn(args.source), to = findColumn(args.target);
	if (!from || !to)
		return;
	var card = from.cards.getAt(args.from);
	from.cards.removeAt(args.from);
	to.cards.insertAt(args.to, card);
	log.add("Moved '" + card.title + "' to " + to.name + " " + (args.to + 1));
}

var mode = Observable("list");
var editing = Observable(false);

function move(list, name) {
	return function(args) {
		var item = list.getAt(args.from);
		list.removeAt(args.from);
		list.insertAt(args.to, item);
		log.add("Moved " + name(item) + " from " + (args.from + 1) + " to " + (args.to + 1));
	};
}

module.exports = {
	tasks: tasks,
	tiles: tiles,
	moveTask: move(tasks, function(t) { return "'" + t.title + "'"; }),
	moveTile: move(tiles, function(t) { return "tile " + t.label; }),
	days: days,
	moveDay: move(days, function(d) { return d.label; }),
	columns: Observable.apply(null, columns),
	moveCard: moveCard,
	isBoard: mode.map(function(m) { return m === "board"; }),
	showBoard: function() { mode.value = "board"; },
	isRow: mode.map(function(m) { return m === "row"; }),
	showRow: function() { mode.value = "row"; },
	isList: mode.map(function(m) { return m === "list"; }),
	isGrid: mode.map(function(m) { return m === "grid"; }),
	showList: function() { mode.value = "list"; },
	showGrid: function() { mode.value = "grid"; },
	editing: editing,
	editLabel: editing.map(function(e) { return e ? "Done" : "Edit"; }),
	toggleEdit: function() {
		editing.value = !editing.value;
		log.add(editing.value ? "Grid: hold a tile and drag it" : "Grid: done");
	}
};
