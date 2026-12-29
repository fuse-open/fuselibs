var Observable = require("FuseJS/Observable");
var log = require("./log");

var senders = ["Ana", "Budi", "Chen", "Dewi", "Eko", "Fatima", "Gita", "Hiro", "Indah", "Joko"];
var subjects = ["Invoice for December", "Team lunch on Friday?", "Your order has shipped", "Design review notes",
	"Flight check-in open", "Weekly report", "Password changed", "Meeting moved to 3pm",
	"Photos from the trip", "Contract draft v2", "Welcome to the beta", "Reminder: dentist"];

var mails = Observable();
var archived = Observable(0), snoozed = Observable(0), deleted = Observable(0);
var nextId = 1;
var selectedCount = Observable(0);
var groupLayout = Observable("Stack");

function toggleLayout() {
	groupLayout.value = groupLayout.value === "Stack" ? "Keep" : "Stack";
	log.add("Group layout: " + groupLayout.value);
}

function addMail(i) {
	var mail = {
		id: nextId++,
		from: senders[i % senders.length],
		subject: subjects[i % subjects.length],
		time: (8 + (i % 10)) + ":" + ((i * 13) % 60 < 10 ? "0" : "") + ((i * 13) % 60),
		selected: Observable(false)
	};
	mail.toggle = function() {
		mail.selected.value = !mail.selected.value;
		selectedCount.value += mail.selected.value ? 1 : -1;
	};
	function file(counter, verb) {
		return function() {
			if (mails.toArray().indexOf(mail) < 0)
				return;
			mails.remove(mail);
			if (mail.selected.value) {
				mail.selected.value = false;
				selectedCount.value--;
			}
			counter.value++;
			log.add(verb + " \"" + mail.subject + "\" from " + mail.from);
		};
	}
	mail.archive = file(archived, "Archived");
	mail.snooze = file(snoozed, "Snoozed");
	mail.remove = file(deleted, "Deleted");
	mail.open = function() { log.add("Opened \"" + mail.subject + "\" (a tap, not a drag)"); };
	mails.add(mail);
}

for (var i = 0; i < 30; i++)
	addMail(i);

function refill() {
	for (var i = 0; i < 10; i++)
		addMail(nextId + i);
	log.add("10 new mails");
}

module.exports = {
	mails: mails,
	archived: archived,
	snoozed: snoozed,
	deleted: deleted,
	refill: refill,
	groupLayout: groupLayout,
	toggleLayout: toggleLayout,
	layoutLabel: groupLayout.map(function(l) { return "Layout: " + l; }),
	selectedLabel: selectedCount.map(function(n) {
		return n === 0 ? "Tap circles to select, drag a selected mail to move them all" : n + " selected, drag one to move all";
	})
};
