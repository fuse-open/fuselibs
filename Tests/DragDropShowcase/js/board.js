var Observable = require("FuseJS/Observable");
var log = require("./log");

var nextId = 1;
var columns = [];

function findCard(id) {
	for (var i = 0; i < columns.length; i++) {
		var cards = columns[i].cards.toArray();
		for (var j = 0; j < cards.length; j++)
			if (cards[j].id === id)
				return { column: columns[i], card: cards[j] };
	}
	return null;
}

function findColumn(key) {
	for (var i = 0; i < columns.length; i++)
		if (columns[i].key === key)
			return columns[i];
	return null;
}

function makeCard(title, tag) {
	var card = { id: nextId++, title: title, tag: tag };
	card.dragStarted = function(args) {
		log.add("Picked up \"" + card.title + "\"");
	};
	card.moveNext = function() {
		var found = findCard(card.id);
		var index = columns.indexOf(found.column);
		if (index === columns.length - 1) {
			log.add("\"" + card.title + "\" is already done");
			return;
		}
		var next = columns[index + 1];
		if (next.limit && next.cards.length >= next.limit) {
			log.add(next.name + " is full, \"" + card.title + "\" stays");
			return;
		}
		found.column.cards.remove(card);
		next.cards.add(card);
		log.add("Button moved \"" + card.title + "\" to " + columns[index + 1].name);
	};
	return card;
}

function makeColumn(key, name, titles, limit) {
	var cards = Observable();
	titles.forEach(function(t) { cards.add(makeCard(t[0], t[1])); });
	var column = { key: key, name: name, cards: cards, limit: limit,
		count: cards.count().map(function(c) { return limit ? c + "/" + limit : "" + c; }),
		hasRoom: cards.count().map(function(c) { return !limit || c < limit; }) };
	column.moveCard = function(args) {
		var source = args.source, target = args.target;
		if (!source || !target) {
			log.add("Drop on column without data (source " + !!source + ", target " + !!target + ")");
			return;
		}
		var found = findCard(source.id);
		var to = findColumn(target.key);
		if (!found || !to) {
			log.add("Drop: card " + source.id + " or column " + target.key + " not found");
			return;
		}
		if (found.column === to) {
			log.add("\"" + found.card.title + "\" dropped on its own column");
			return;
		}
		found.column.cards.remove(found.card);
		to.cards.add(found.card);
		log.add("Moved \"" + found.card.title + "\" " + found.column.name + " -> " + to.name + " (data " + args.data + ")");
	};
	columns.push(column);
	return column;
}

makeColumn("todo", "To do", [
	["Write release notes", "docs"], ["Fix login crash", "bug"], ["Design onboarding", "design"],
	["Update app icon", "design"], ["Translate settings", "i18n"], ["Push notification copy", "docs"],
	["Profile list scrolling", "perf"], ["Dark mode colors", "design"], ["Offline banner", "feature"],
	["Rate-the-app prompt", "feature"], ["Clean up analytics", "chore"], ["Accessibility labels", "a11y"]
]);
makeColumn("doing", "Doing", [
	["Payment screen", "feature"], ["Image cache", "perf"], ["Search filters", "feature"]
], 4);
makeColumn("done", "Done", [
	["Splash screen", "design"], ["Sign in with email", "feature"]
]);

var adds = 0;
function addCard() {
	adds++;
	columns[0].cards.insertAt(0, makeCard("New task " + adds, "new"));
	log.add("Added \"New task " + adds + "\"");
}

function deleteCard(args) {
	var source = args.source;
	var found = source ? findCard(source.id) : null;
	if (!found) {
		log.add("Trash: card not found");
		return;
	}
	found.column.cards.remove(found.card);
	log.add("Deleted \"" + found.card.title + "\" from " + found.column.name);
}

module.exports = {
	columns: Observable.apply(null, columns),
	addCard: addCard,
	deleteCard: deleteCard
};
