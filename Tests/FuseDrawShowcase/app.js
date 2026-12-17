var Observable = require("FuseJS/Observable");
var Timer = require("FuseJS/Timer");
var Memory = require("Memory");

var AUTO_SOAK = false;
var tour = Observable(false);
var memory = Observable("");
var scrolled = Observable(false);

var pages = [
	{ label: "Gradients", route: "gradients" },
	{ label: "Shapes", route: "shapes" },
	{ label: "Clip", route: "clip" },
	{ label: "Text", route: "text" },
	{ label: "Patterns", route: "patterns" },
	{ label: "Effects", route: "effects" },
	{ label: "Blend", route: "blend" },
	{ label: "Compose", route: "compose" },
	{ label: "Stress", route: "stress" }
];
var tourPages = 8;
var stressIndex = 8;

var tabs = pages.map(function(p, i) {
	var tab = { label: p.label, active: Observable(i === 0) };
	tab.go = function() { show(i); tour.value = false; };
	return tab;
});

var current = 0;
function show(i) {
	current = i;
	scrolled.value = false;
	Timer.create(function() { if (current === i) scrolled.value = true; }, 2800, false);
	tabs.forEach(function(t, k) { t.active.value = (k === i); });
	router.goto(pages[i].route);
}

Timer.create(function() {
	if (tour.value) show((current + 1) % tourPages);
}, 7000, true);

// ---- stress scenarios -------------------------------------------------------------------

var palette = ["#f43f5e", "#f97316", "#facc15", "#22c55e", "#06b6d4", "#3b82f6", "#8b5cf6", "#ec4899"];
function makeItems(count, seed) {
	var items = [];
	for (var i = 0; i < count; i++) {
		var a = palette[(i + seed) % palette.length];
		var b = palette[(i * 3 + seed + 2) % palette.length];
		items.push({
			title: "Item " + (seed * 1000 + i),
			subtitle: "Gradient, ring and pattern " + ((i * 37 + seed) % 100) + "%",
			c1: a,
			c2: b,
			shadow: a + "88",
			progress: ((i * 37 + seed * 11) % 100) / 100
		});
	}
	return items;
}

var stressMode = Observable("animated");
var tileCount = Observable(1);
var churnItems = Observable();
var churnCycles = Observable(0);
churnItems.replaceAll(makeItems(24, 0));

var modeChips = [
	{ label: "Animated", id: "animated" },
	{ label: "Churn", id: "churn" }
].map(function(m) {
	m.active = Observable(m.id === "animated");
	m.go = function() { soakStop(); setMode(m.id); };
	return m;
});
var tileChips = [
	{ label: "x1", count: 1 },
	{ label: "x3", count: 3 },
	{ label: "x6", count: 6 }
].map(function(t) {
	t.active = Observable(t.count === 1);
	t.go = function() { soakStop(); setTiles(t.count); };
	return t;
});

function setMode(id) {
	stressMode.value = id;
	modeChips.forEach(function(m) { m.active.value = (m.id === id); });
}
function setTiles(count) {
	tileCount.value = count;
	tileChips.forEach(function(t) { t.active.value = (t.count === count); });
}

var churnSeed = 0;
Timer.create(function() {
	if (stressMode.value !== "churn" || current !== stressIndex) return;
	churnSeed++;
	churnItems.replaceAll(makeItems(24, churnSeed));
	churnCycles.value = churnSeed;
}, 700, true);

// ---- soak -------------------------------------------------------------------------------

var soakRunning = Observable(false);
var soakStatus = Observable("");
var soakSteps = [
	{ mode: "animated", tiles: 1, seconds: 20, label: "animated x1" },
	{ mode: "animated", tiles: 3, seconds: 20, label: "animated x3" },
	{ mode: "animated", tiles: 6, seconds: 20, label: "animated x6" },
	{ mode: "churn", tiles: 1, seconds: 24, label: "churn" },
	{ mode: "pages", tiles: 1, seconds: 24, label: "page churn" }
];
var soakIndex = 0;
var soakStepStart = 0;
var soakStart = 0;
var soakCycle = 0;
var soakBaseline = 0;
var pageChurnIndex = 0;
var lastFps = 0;
var lastWorst = 0;
var lastMb = 0;

function nowSeconds() { return new Date().getTime() / 1000; }

function applySoakStep() {
	var step = soakSteps[soakIndex];
	soakStepStart = nowSeconds();
	if (step.mode === "pages") {
		pageChurnIndex = 0;
	} else {
		if (current !== stressIndex) show(stressIndex);
		setMode(step.mode);
		setTiles(step.tiles);
	}
}

function soakStart_() {
	soakRunning.value = true;
	soakIndex = 0;
	soakCycle = 0;
	soakBaseline = 0;
	soakStart = nowSeconds();
	tour.value = false;
	show(stressIndex);
	applySoakStep();
	console.log("SOAK start");
}
function soakStop() {
	if (!soakRunning.value) return;
	soakRunning.value = false;
	soakStatus.value = "stopped";
	console.log("SOAK stop");
}

Timer.create(function() {
	if (!soakRunning.value) return;
	var step = soakSteps[soakIndex];
	if (step.mode === "pages") {
		pageChurnIndex = (pageChurnIndex + 1) % tourPages;
		show(pageChurnIndex);
	}
	if (nowSeconds() - soakStepStart >= step.seconds) {
		soakIndex++;
		if (soakIndex >= soakSteps.length) {
			soakIndex = 0;
			soakCycle++;
			show(stressIndex);
			Timer.create(function() {
				if (soakBaseline === 0) soakBaseline = lastMb;
				console.log("SOAKCYCLE n=" + soakCycle + " mb=" + lastMb.toFixed(1) + " baseline=" + soakBaseline.toFixed(1));
			}, 2500, false);
		}
		applySoakStep();
	}
}, step_interval(), true);
function step_interval() { return 500; }

Timer.create(function() {
	var mb = Memory.megabytes();
	var frames = Memory.frames().split(" ");
	lastMb = mb;
	lastFps = parseFloat(frames[0]);
	lastWorst = parseFloat(frames[1]);
	memory.value = Math.round(mb) + " MB  " + Math.round(lastFps) + " fps";
	if (soakRunning.value) {
		var elapsed = nowSeconds() - soakStart;
		var delta = soakBaseline > 0 ? " (" + (mb - soakBaseline >= 0 ? "+" : "") + (mb - soakBaseline).toFixed(0) + " vs cycle 1)" : "";
		soakStatus.value = Math.floor(elapsed / 60) + "m " + Math.floor(elapsed % 60) + "s, cycle " + (soakCycle + 1) + ", " + soakSteps[soakIndex].label + ", " + Math.round(mb) + " MB" + delta;
		console.log("SOAK t=" + elapsed.toFixed(0) + " cycle=" + soakCycle + " step=" + soakSteps[soakIndex].label + " mb=" + mb.toFixed(1) + " fps=" + lastFps + " worstms=" + lastWorst);
	}
}, 1000, true);

if (AUTO_SOAK) Timer.create(function() { soakStart_(); }, 2000, false);

module.exports = {
	tour: tour, tabs: tabs, scrolled: scrolled, memory: memory,
	stressMode: stressMode, churnItems: churnItems, churnCycles: churnCycles,
	tileCount: tileCount,
	modeChips: modeChips, tileChips: tileChips,
	soakRunning: soakRunning, soakStatus: soakStatus,
	toggleSoak: function() { if (soakRunning.value) soakStop(); else soakStart_(); }
};
