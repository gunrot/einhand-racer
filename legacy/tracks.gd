extends RefCounted
## Vordefinierte Strecken mit Checkpoints, Zeitlimit und Ziel.
## "events": feste Strecken-Ereignisse [Start in m, Art, Länge in m] (siehe track_events.gd).
## "crests": Kuppen und Senken [Anfang in m, Länge in m, Höhe in m] (negativ = Senke); bei Tempo hebt man ab (course.gd).
## Jede Strecke ist eine Liste von Abschnitten: [Länge in m, Kurve (-1..1), Höhe am Ende des Abschnitts (m), Verkehr (Faktor)].
## Die Kurve wird an den Übergängen weich verschliffen, die Höhe läuft sanft von Abschnitt zu Abschnitt.
## Auswahl und Bestzeiten bleiben über Neustarts der Szene erhalten (statische Variablen und Speicherdatei).

const SAVE_PATH := "user://einhand_racer.cfg"
const Difficulty := preload("res://difficulty.gd")
const ENDLESS := -1
const BLEND := 70.0           # halbe Breite der weichen Kurvenübergänge

static var current := -1      # gewählte Strecke (-1 = Endlos)
static var menu_pending := true

const LIST := [
	{
		"id": "staubtal", "name": "STAUBTAL-SPRINT", "sub": "Wüste  ·  leicht", "biome": 1,
		"start_time": 24.0, "cp_every": 900.0, "cp_bonus": 15.0, "d0": 0.0, "d1": 0.5,
		"gold": 58.0, "silver": 68.0,
		"events": [[700, "pads", 280], [1500, "jump"], [2300, "works", 300], [3500, "jump"], [3900, "pads", 280]],
		"sections": [
			[400, 0.0, 0.0, 0.8], [300, 0.9, 3.0, 0.9], [250, -1.1, 6.0, 0.9], [300, 0.0, 2.0, 1.0],
			[400, 1.4, 10.0, 1.0], [200, -0.6, 14.0, 1.0], [350, 0.0, 8.0, 1.1], [300, -1.5, 4.0, 1.1],
			[250, 1.2, 0.0, 1.1], [350, 0.0, -3.0, 1.2], [300, 1.6, 2.0, 1.2], [250, -1.6, 6.0, 1.2],
			[300, 0.5, 2.0, 1.3], [250, -1.0, 0.0, 1.3], [300, 0.0, 0.0, 1.3],
		],
		"crests": [[1140, 140, 5.5], [1990, 130, 5.0], [2940, 150, 6.0], [3250, 110, -4.5], [4250, 130, 5.0]],
	},
	{
		"id": "schneepass", "name": "SCHNEEPASS", "sub": "Schnee  ·  mittel", "biome": 2,
		"start_time": 22.0, "cp_every": 1000.0, "cp_bonus": 16.0, "d0": 0.25, "d1": 0.8,
		"gold": 78.0, "silver": 90.0,
		"events": [[800, "jam", 380], [1700, "jump"], [2400, "oncoming", 500], [3500, "works", 300], [4300, "pads", 280], [5200, "jump"]],
		"sections": [
			[400, 0.0, 0.0, 1.0], [300, 1.0, 6.0, 1.0], [250, -1.4, 12.0, 1.0], [250, 1.4, 18.0, 1.1],
			[400, 0.0, 26.0, 1.1], [300, -1.8, 32.0, 1.1], [300, 1.8, 38.0, 1.2], [400, 0.3, 40.0, 1.2],
			[300, -1.0, 34.0, 1.2], [300, 1.2, 24.0, 1.2], [400, 0.0, 14.0, 1.3], [250, -1.6, 10.0, 1.3],
			[250, 1.6, 6.0, 1.3], [400, -0.4, 12.0, 1.4], [300, 1.1, 16.0, 1.4], [300, -1.3, 8.0, 1.4],
			[500, 0.0, 0.0, 1.5], [400, 0.8, 0.0, 1.5],
		],
		"crests": [[1290, 140, 5.5], [2040, 130, -5.0], [3040, 150, 6.0], [3940, 140, 5.5], [4740, 150, 6.0], [5490, 140, 5.5]],
	},
	{
		"id": "stadtrennen", "name": "STADTRENNEN", "sub": "Stadt  ·  mittel", "biome": 3,
		"start_time": 22.0, "cp_every": 1000.0, "cp_bonus": 16.0, "d0": 0.3, "d1": 0.9,
		"gold": 77.0, "silver": 89.0,
		"events": [[700, "jam", 400], [1500, "works", 300], [2300, "oncoming", 600], [3300, "pads", 280], [4000, "jam", 400], [5000, "jump"]],
		"sections": [
			[400, 0.0, 0.0, 1.0], [250, 1.2, 2.0, 1.0], [300, 0.0, 4.0, 1.0], [250, -1.2, 4.0, 1.1],
			[400, 0.0, 6.0, 1.1], [200, 1.6, 6.0, 1.1], [200, -1.6, 6.0, 1.2], [400, 0.0, 2.0, 1.2],
			[300, 1.0, 0.0, 1.2], [300, -0.8, 0.0, 1.2], [400, 0.0, 4.0, 1.3], [250, 1.5, 8.0, 1.3],
			[250, -1.5, 8.0, 1.3], [400, 0.0, 4.0, 1.4], [300, 1.2, 0.0, 1.4], [300, -1.2, 0.0, 1.4],
			[350, 0.6, 2.0, 1.5], [400, -0.9, 0.0, 1.5], [350, 0.0, 0.0, 1.5],
		],
		"crests": [[1190, 110, 4.5], [1300, 110, 4.5], [1940, 120, 5.0], [2990, 110, 4.5], [3100, 110, 4.5], [3690, 120, 5.0], [4540, 110, 4.5], [4650, 110, 5.0], [5290, 120, 5.0], [5490, 120, 5.0]],
	},
	{
		"id": "waldrausch", "name": "WALDRAUSCH", "sub": "Wald  ·  schwer", "biome": 0,
		"start_time": 22.0, "cp_every": 1000.0, "cp_bonus": 16.0, "d0": 0.45, "d1": 1.2,
		"gold": 104.0, "silver": 118.0,
		"events": [[800, "oncoming", 520], [1800, "jump"], [2500, "works", 330], [3300, "jam", 380], [4300, "jump"], [5000, "oncoming", 600], [6000, "pads", 300], [6800, "works", 300]],
		"sections": [
			[400, 0.0, 0.0, 1.1], [300, 1.2, 6.0, 1.2], [250, -1.6, 12.0, 1.2], [300, 0.0, 18.0, 1.3],
			[250, 2.0, 22.0, 1.3], [250, -2.0, 22.0, 1.3], [400, 0.0, 12.0, 1.4], [300, 1.4, 4.0, 1.4],
			[300, -1.0, -4.0, 1.5], [400, 0.0, -8.0, 1.5], [250, 1.8, 0.0, 1.5], [250, -1.8, 10.0, 1.6],
			[400, 0.4, 20.0, 1.6], [300, -1.4, 26.0, 1.6], [300, 1.6, 20.0, 1.7], [400, 0.0, 10.0, 1.7],
			[250, -2.0, 6.0, 1.7], [250, 2.0, 2.0, 1.8], [400, 0.0, -4.0, 1.8], [300, 1.2, 0.0, 1.8],
			[300, -1.2, 4.0, 1.8], [400, 0.6, 2.0, 1.8], [300, 0.0, 0.0, 1.8], [400, -0.8, 0.0, 1.8],
			[350, 0.0, 0.0, 1.8],
		],
		"crests": [[1440, 140, 6.0], [2140, 150, 6.0], [2940, 130, -5.0], [3840, 150, 6.0], [4540, 140, 6.0], [5690, 140, 6.0], [6440, 150, 6.0], [7240, 130, 5.5], [7400, 130, 5.5]],
	},
	{
		"id": "alpenpass", "name": "ALPENPASS", "sub": "Alpen  ·  schwer", "biome": 4,
		"start_time": 22.0, "cp_every": 1000.0, "cp_bonus": 16.0, "d0": 0.4, "d1": 1.1,
		"gold": 91.0, "silver": 105.0,
		"events": [[450, "pads", 250], [1150, "works", 300], [1700, "jump"], [2500, "oncoming", 500], [3700, "jam", 380], [4300, "jump"], [5100, "works", 300], [6300, "pads", 300]],
		"sections": [
			[350, 0.0, 0.0, 1.0], [350, 0.9, 3.2, 1.03], [350, -1.0, 9.0, 1.05], [350, 1.2, 16.0, 1.08],
			[350, -1.2, 22.0, 1.11], [350, 0.9, 24.8, 1.13], [350, -1.0, 20.6, 1.16], [350, 0.0, 14.0, 1.18],
			[350, 1.1, 11.8, 1.21], [350, -1.3, 16.0, 1.24], [350, 1.3, 21.6, 1.26], [350, -1.0, 25.6, 1.29],
			[350, 0.9, 27.0, 1.32], [350, -1.2, 20.0, 1.34], [350, 1.1, 12.0, 1.37], [350, -1.1, 4.8, 1.39],
			[350, 1.0, 0.6, 1.42], [350, -0.9, 6.0, 1.45], [350, 0.6, 7.0, 1.47], [350, 0.0, 0.0, 1.5],
		],
	},
	{
		"id": "dorfrunde", "name": "DORFRUNDE", "sub": "Dorf  ·  leicht", "biome": 5,
		"start_time": 24.0, "cp_every": 1000.0, "cp_bonus": 15.0, "d0": 0.0, "d1": 0.5,
		"gold": 65.0, "silver": 76.0,
		"events": [[650, "pads", 250], [1600, "jump"], [2700, "works", 280], [3700, "pads", 250]],
		"sections": [
			[400, 0.0, 0.0, 0.8], [400, 0.7, 2.0, 0.8], [350, -0.8, 4.0, 0.9], [400, 0.0, 8.0, 0.9],
			[350, 1.0, 4.0, 0.9], [350, -1.0, 2.0, 1.0], [400, 0.0, 0.0, 1.0], [300, 0.8, 3.0, 1.0],
			[300, -0.6, 6.0, 1.1], [400, 0.0, 4.0, 1.1], [350, 1.2, 2.0, 1.1], [350, -1.2, 0.0, 1.2],
			[350, 0.5, 0.0, 1.2], [300, 0.0, 0.0, 1.2],
		],
		"crests": [[1150, 140, 4.5], [2150, 140, 5.0], [3300, 150, 5.0], [4300, 140, 4.5]],
	},
	{
		"id": "kirchturm", "name": "KIRCHTURM-RALLYE", "sub": "Dorf  ·  mittel", "biome": 5,
		"start_time": 22.0, "cp_every": 1000.0, "cp_bonus": 16.0, "d0": 0.3, "d1": 0.9,
		"gold": 84.0, "silver": 98.0,
		"events": [[750, "jam", 350], [1700, "jump"], [2300, "oncoming", 500], [3300, "works", 300], [4200, "pads", 280],
				[5100, "jam", 350], [5900, "jump"]],
		"sections": [
			[400, 0.0, 0.0, 1.0], [300, 1.0, 4.0, 1.0], [250, -1.4, 8.0, 1.0], [300, 0.0, 12.0, 1.1],
			[250, 1.6, 16.0, 1.1], [250, -1.6, 18.0, 1.1], [400, 0.0, 12.0, 1.2], [300, 1.2, 6.0, 1.2],
			[300, -1.2, 2.0, 1.2], [400, 0.0, 6.0, 1.3], [250, 1.6, 10.0, 1.3], [250, -1.6, 14.0, 1.3],
			[400, 0.5, 10.0, 1.4], [300, -1.0, 4.0, 1.4], [300, 1.4, 0.0, 1.4], [400, 0.0, 4.0, 1.5],
			[300, -1.2, 8.0, 1.5], [300, 1.2, 4.0, 1.5], [400, 0.0, 0.0, 1.5], [450, 0.8, 0.0, 1.5],
		],
		"crests": [[1250, 130, 5.0], [1385, 130, 5.5], [2000, 140, 5.5], [2900, 130, -5.0], [3700, 140, 6.0],
				[4600, 130, 5.5], [4735, 130, 5.5], [5550, 140, 5.5], [6100, 140, 5.0]],
	},
	{
		"id": "landstrasse", "name": "LANDSTRASSEN-HATZ", "sub": "Dorf  ·  schwer", "biome": 5,
		"start_time": 22.0, "cp_every": 1000.0, "cp_bonus": 16.0, "d0": 0.5, "d1": 1.3,
		"gold": 104.0, "silver": 118.0,
		"events": [[600, "oncoming", 500], [1500, "jump"], [2100, "works", 320], [2900, "jam", 380], [3800, "oncoming", 600],
				[4800, "jump"], [5300, "works", 320], [6100, "oncoming", 500], [7000, "pads", 300]],
		"sections": [
			[350, 0.0, 0.0, 1.2], [250, 1.4, 6.0, 1.2], [200, -1.8, 10.0, 1.3], [200, 1.8, 14.0, 1.3],
			[350, 0.0, 20.0, 1.3], [250, -2.0, 24.0, 1.4], [250, 2.0, 26.0, 1.4], [400, 0.0, 18.0, 1.4],
			[250, 1.6, 10.0, 1.5], [200, -2.0, 6.0, 1.5], [200, 2.0, 2.0, 1.5], [400, 0.0, -4.0, 1.6],
			[300, -1.4, 0.0, 1.6], [300, 1.4, 8.0, 1.6], [400, 0.0, 16.0, 1.7], [250, -2.0, 22.0, 1.7],
			[250, 2.0, 18.0, 1.7], [400, 0.6, 10.0, 1.8], [250, -1.8, 4.0, 1.8], [250, 1.8, 0.0, 1.8],
			[400, 0.0, 6.0, 1.8], [300, -1.6, 12.0, 1.9], [300, 1.6, 6.0, 1.9], [400, 0.0, 0.0, 1.9],
			[350, -1.0, 0.0, 1.9], [550, 0.0, 0.0, 1.9],
		],
		"crests": [[1250, 130, 6.0], [1750, 130, 6.0], [2550, 120, -5.5], [3400, 130, 6.0], [3540, 130, 6.0], [4500, 140, 6.0],
				[4950, 130, 6.0], [5750, 130, 6.0], [6700, 140, 6.0], [7450, 130, 6.0], [7590, 130, 6.0]],
	},
	{
		"id": "altstadt", "name": "ALTSTADT-BUMMEL", "sub": "Kleinstadt  ·  leicht", "biome": 6,
		"start_time": 24.0, "cp_every": 1000.0, "cp_bonus": 15.0, "d0": 0.0, "d1": 0.5,
		"gold": 65.0, "silver": 76.0,
		"events": [[600, "pads", 250], [2000, "jump"], [2900, "jam", 350], [4000, "pads", 250]],
		"sections": [
			[400, 0.0, 0.0, 0.9], [300, 0.8, 2.0, 0.9], [300, -0.8, 4.0, 1.0], [400, 0.0, 6.0, 1.0],
			[250, 1.0, 8.0, 1.0], [250, -1.0, 6.0, 1.0], [400, 0.0, 4.0, 1.1], [300, 0.7, 2.0, 1.1],
			[300, -0.9, 0.0, 1.1], [400, 0.0, 2.0, 1.2], [300, 1.1, 4.0, 1.2], [300, -1.1, 8.0, 1.2],
			[400, 0.4, 4.0, 1.2], [700, 0.0, 0.0, 1.2],
		],
		"crests": [[1100, 140, 4.5], [2400, 130, 5.0], [3400, 140, 5.0], [4400, 130, 4.5]],
	},
	{
		"id": "marktplatz", "name": "MARKTPLATZ-SPRINT", "sub": "Kleinstadt  ·  mittel", "biome": 6,
		"start_time": 22.0, "cp_every": 1000.0, "cp_bonus": 16.0, "d0": 0.3, "d1": 0.9,
		"gold": 84.0, "silver": 98.0,
		"events": [[700, "jam", 350], [1300, "jump"], [2100, "oncoming", 500], [3500, "works", 300], [4200, "jump"],
				[5000, "jam", 350], [5800, "pads", 280]],
		"sections": [
			[400, 0.0, 0.0, 1.0], [250, 1.2, 4.0, 1.0], [250, -1.4, 8.0, 1.1], [300, 0.0, 12.0, 1.1],
			[250, 1.6, 14.0, 1.1], [250, -1.6, 12.0, 1.2], [400, 0.0, 8.0, 1.2], [250, 1.4, 4.0, 1.2],
			[250, -1.4, 0.0, 1.2], [400, 0.0, 4.0, 1.3], [300, 1.6, 8.0, 1.3], [300, -1.6, 12.0, 1.3],
			[400, 0.0, 16.0, 1.4], [250, 1.2, 10.0, 1.4], [250, -1.2, 4.0, 1.4], [400, 0.0, 0.0, 1.5],
			[300, 1.4, 4.0, 1.5], [300, -1.4, 6.0, 1.5], [400, 0.0, 2.0, 1.5], [600, 0.6, 0.0, 1.5],
		],
		"crests": [[1500, 120, 5.0], [1700, 110, 4.5], [2800, 120, -5.0], [3050, 110, 5.0], [3900, 120, 5.5],
				[4500, 120, 5.5], [4630, 120, 5.5], [5450, 120, 5.0], [6150, 120, 5.0]],
	},
	{
		"id": "stadttor", "name": "STADTTOR-JAGD", "sub": "Kleinstadt  ·  schwer", "biome": 6,
		"start_time": 22.0, "cp_every": 1000.0, "cp_bonus": 16.0, "d0": 0.5, "d1": 1.3,
		"gold": 101.0, "silver": 115.0,
		"events": [[500, "oncoming", 500], [1250, "jump"], [2000, "works", 320], [2700, "jam", 380], [3500, "oncoming", 550],
				[4300, "works", 300], [5000, "jump"], [5600, "oncoming", 500], [6600, "jam", 380], [7200, "pads", 250]],
		"sections": [
			[350, 0.0, 0.0, 1.3], [200, 1.8, 4.0, 1.3], [200, -1.8, 8.0, 1.3], [300, 0.0, 12.0, 1.4],
			[200, 2.0, 14.0, 1.4], [200, -2.0, 12.0, 1.4], [350, 0.0, 8.0, 1.5], [250, 1.6, 4.0, 1.5],
			[250, -1.8, 0.0, 1.5], [350, 0.0, 6.0, 1.6], [200, 2.0, 10.0, 1.6], [200, -2.0, 14.0, 1.6],
			[350, 0.0, 18.0, 1.7], [250, 1.6, 12.0, 1.7], [250, -1.6, 6.0, 1.7], [350, 0.0, 2.0, 1.8],
			[200, 1.8, 6.0, 1.8], [200, -1.8, 10.0, 1.8], [350, 0.0, 6.0, 1.9], [250, 1.4, 2.0, 1.9],
			[250, -1.4, 0.0, 1.9], [350, 0.0, 4.0, 1.9], [300, 1.0, 0.0, 1.9], [400, 0.0, 0.0, 1.9],
			[300, -1.6, 4.0, 1.9], [300, 1.6, 8.0, 1.9], [350, 0.0, 4.0, 1.9], [300, -1.0, 0.0, 1.9],
		],
		"crests": [[1550, 110, 5.5], [1720, 110, 5.5], [2400, 100, -5.0], [3150, 110, 5.5], [4120, 110, 5.5],
				[4700, 110, 6.0], [5150, 110, 6.0], [5300, 110, 5.0], [6200, 110, 6.0], [6350, 110, 5.5],
				[7045, 90, 5.0], [7520, 110, 5.5]],
	},
	{
		"id": "riviera", "name": "RIVIERA-CRUISE", "sub": "Küste  ·  leicht", "biome": 7,
		"start_time": 24.0, "cp_every": 1000.0, "cp_bonus": 15.0, "d0": 0.0, "d1": 0.5,
		"gold": 65.0, "silver": 76.0,
		"events": [[650, "pads", 250], [1700, "jump"], [2700, "works", 280], [3900, "pads", 250]],
		"sections": [
			[400, 0.0, 0.0, 0.8], [350, 0.7, 4.0, 0.8], [350, -0.9, 8.0, 0.9], [400, 0.0, 10.0, 0.9],
			[300, 1.0, 12.0, 0.9], [300, -1.0, 10.0, 1.0], [400, 0.0, 8.0, 1.0], [350, 0.8, 6.0, 1.0],
			[350, -0.8, 8.0, 1.1], [400, 0.0, 12.0, 1.1], [300, 1.2, 14.0, 1.1], [300, -1.2, 10.0, 1.2],
			[350, 0.5, 6.0, 1.2], [450, 0.0, 4.0, 1.2],
		],
		"crests": [[1150, 140, 4.5], [2200, 140, 5.0], [3300, 150, 5.0], [4400, 140, 4.5]],
	},
	{
		"id": "klippe", "name": "KLIPPENSTRASSE", "sub": "Küste  ·  mittel", "biome": 7,
		"start_time": 22.0, "cp_every": 1000.0, "cp_bonus": 16.0, "d0": 0.3, "d1": 0.9,
		"gold": 84.0, "silver": 98.0,
		"events": [[800, "pads", 250], [1500, "oncoming", 400], [2400, "jump"], [3000, "works", 300], [3700, "jam", 350],
				[4500, "oncoming", 500], [5700, "jump"]],
		"sections": [
			[450, 0.0, 0.0, 1.0], [500, 0.9, 10.0, 1.0], [300, 0.0, 18.0, 1.0], [450, -1.2, 26.0, 1.1],
			[200, 1.8, 30.0, 1.1], [200, -1.8, 34.0, 1.1], [500, 0.6, 36.0, 1.2], [500, -0.9, 24.0, 1.2],
			[300, 0.0, 14.0, 1.2], [400, 1.3, 8.0, 1.3], [400, -1.3, 12.0, 1.3], [500, 0.4, 22.0, 1.3],
			[200, -1.8, 28.0, 1.4], [200, 1.8, 30.0, 1.4], [400, -0.8, 20.0, 1.4], [500, 0.9, 8.0, 1.5],
			[500, 0.0, 2.0, 1.5],
		],
		"crests": [[1150, 150, 6.0], [2600, 150, 6.0], [3380, 140, -5.0], [4130, 140, 5.5], [5150, 150, 6.0], [5950, 150, 5.5]],
	},
	{
		"id": "amalfi", "name": "AMALFI-HATZ", "sub": "Küste  ·  schwer", "biome": 7,
		"start_time": 22.0, "cp_every": 1000.0, "cp_bonus": 16.0, "d0": 0.5, "d1": 1.3,
		"gold": 104.0, "silver": 118.0,
		"events": [[500, "oncoming", 450], [1300, "works", 300], [2000, "jam", 400], [2900, "oncoming", 500], [3800, "pads", 250],
				[4400, "works", 300], [5100, "oncoming", 550], [6000, "jam", 400], [6800, "jump"], [7300, "pads", 250]],
		"sections": [
			[300, 0.0, 4.0, 1.2], [180, 2.0, 8.0, 1.3], [180, -2.0, 12.0, 1.3], [220, 1.6, 16.0, 1.3],
			[180, -2.0, 20.0, 1.4], [300, 0.0, 24.0, 1.4], [180, 2.0, 28.0, 1.4], [180, -2.0, 30.0, 1.5],
			[220, 1.2, 26.0, 1.5], [180, -1.8, 20.0, 1.5], [180, 1.8, 14.0, 1.6], [300, 0.0, 10.0, 1.6],
			[200, -2.0, 12.0, 1.6], [200, 2.0, 16.0, 1.7], [180, -1.6, 22.0, 1.7], [180, 1.6, 26.0, 1.7],
			[300, 0.0, 28.0, 1.8], [180, -2.0, 24.0, 1.8], [180, 2.0, 18.0, 1.8], [220, -1.4, 12.0, 1.8],
			[180, 1.8, 8.0, 1.9], [300, 0.0, 6.0, 1.9], [180, -2.0, 10.0, 1.9], [180, 2.0, 16.0, 1.9],
			[220, -1.6, 22.0, 1.9], [180, 1.6, 28.0, 1.9], [300, 0.0, 30.0, 1.9], [180, -2.0, 24.0, 1.9],
			[180, 2.0, 18.0, 1.9], [220, -1.4, 12.0, 1.9], [180, 1.8, 8.0, 1.9], [300, 0.0, 6.0, 1.9],
			[200, -1.6, 8.0, 1.9], [200, 1.6, 6.0, 1.9], [300, -0.8, 4.0, 1.9], [460, 0.0, 4.0, 1.9],
		],
		"crests": [[1050, 120, 5.0], [1700, 120, -5.0], [2500, 120, 5.5], [3500, 120, 5.5], [4130, 130, 5.5],
				[4800, 120, 5.0], [5750, 120, 5.5], [6500, 120, 6.0], [7000, 140, 6.0], [7620, 120, 5.0]],
	},
	{
		"id": "weinlese", "name": "WEINLESE-TOUR", "sub": "Herbst  ·  leicht", "biome": 8,
		"start_time": 24.0, "cp_every": 1000.0, "cp_bonus": 15.0, "d0": 0.0, "d1": 0.5,
		"gold": 65.0, "silver": 76.0,
		"events": [[700, "pads", 250], [1700, "jump"], [2700, "jam", 350], [3900, "pads", 250]],
		"sections": [
			[400, 0.0, 0.0, 0.8], [400, 0.8, 4.0, 0.8], [350, -0.9, 8.0, 0.9], [350, 0.6, 12.0, 0.9],
			[400, 0.0, 10.0, 0.9], [350, -1.1, 6.0, 1.0], [350, 1.1, 4.0, 1.0], [400, 0.0, 8.0, 1.0],
			[350, -0.7, 12.0, 1.1], [350, 0.9, 8.0, 1.1], [400, 0.0, 4.0, 1.1], [350, -1.2, 2.0, 1.2],
			[400, 0.5, 0.0, 1.2], [150, 0.0, 0.0, 1.2],
		],
		"crests": [[1200, 140, 5.0], [2200, 140, 5.0], [3300, 150, 5.0], [4400, 140, 4.5]],
	},
	{
		"id": "herbstwald", "name": "HERBSTWALD-RALLYE", "sub": "Herbst  ·  mittel", "biome": 8,
		"start_time": 22.0, "cp_every": 1000.0, "cp_bonus": 16.0, "d0": 0.3, "d1": 0.9,
		"gold": 84.0, "silver": 98.0,
		"events": [[600, "oncoming", 400], [1400, "jump"], [2000, "works", 300], [2800, "jam", 350], [3600, "oncoming", 500],
				[4500, "jump"], [5200, "pads", 280]],
		"sections": [
			[350, 0.0, 0.0, 1.0], [200, 1.6, 3.0, 1.0], [200, -1.6, 6.0, 1.0], [400, 0.0, 10.0, 1.1],
			[300, 1.2, 14.0, 1.1], [300, -1.4, 18.0, 1.1], [200, 1.8, 20.0, 1.2], [400, 0.0, 16.0, 1.2],
			[250, -1.6, 12.0, 1.2], [250, 1.6, 8.0, 1.3], [400, 0.0, 4.0, 1.3], [300, -1.2, 8.0, 1.3],
			[300, 1.2, 14.0, 1.4], [400, 0.0, 20.0, 1.4], [200, -1.8, 22.0, 1.4], [200, 1.8, 18.0, 1.5],
			[400, 0.0, 12.0, 1.5], [300, -1.0, 6.0, 1.5], [300, 1.0, 2.0, 1.5], [400, 0.0, 0.0, 1.5],
			[450, -0.6, 0.0, 1.5],
		],
		"crests": [[1100, 130, 5.5], [1650, 130, 5.5], [2450, 130, -5.0], [3250, 120, 5.5], [4200, 130, 5.5],
				[4700, 130, 6.0], [5600, 130, 5.5], [6000, 130, 5.0]],
	},
	{
		"id": "rebhang", "name": "REBHANG-HATZ", "sub": "Herbst  ·  schwer", "biome": 8,
		"start_time": 22.0, "cp_every": 1000.0, "cp_bonus": 16.0, "d0": 0.5, "d1": 1.3,
		"gold": 101.0, "silver": 115.0,
		"events": [[500, "oncoming", 400], [1500, "works", 300], [2200, "jump"], [2800, "jam", 380], [3600, "oncoming", 500],
				[4500, "works", 300], [5200, "jump"], [5800, "oncoming", 500], [6700, "jam", 380], [7300, "pads", 250]],
		"sections": [
			[300, 0.0, 0.0, 1.3], [250, 1.4, 8.0, 1.3], [180, -2.0, 14.0, 1.3], [180, 2.0, 20.0, 1.4],
			[180, -2.0, 26.0, 1.4], [300, 0.0, 32.0, 1.4], [250, 1.6, 34.0, 1.5], [300, -1.2, 26.0, 1.5],
			[300, 1.2, 16.0, 1.5], [300, 0.0, 8.0, 1.6], [200, -1.8, 4.0, 1.6], [200, 1.8, 8.0, 1.6],
			[180, -2.0, 14.0, 1.7], [180, 2.0, 20.0, 1.7], [180, -2.0, 26.0, 1.7], [300, 0.0, 30.0, 1.8],
			[300, 1.4, 24.0, 1.8], [300, -1.4, 16.0, 1.8], [300, 0.0, 8.0, 1.9], [200, 1.8, 4.0, 1.9],
			[200, -1.8, 2.0, 1.9], [300, 0.0, 6.0, 1.9], [250, 1.2, 10.0, 1.9], [250, -1.2, 6.0, 1.9],
			[300, 0.0, 2.0, 1.9], [400, 0.8, 0.0, 1.9], [350, 0.0, 0.0, 1.9], [300, -1.4, 4.0, 1.9],
			[300, 1.4, 8.0, 1.9], [270, 0.0, 0.0, 1.9],
		],
		"crests": [[1100, 120, 5.5], [1900, 120, -5.0], [2400, 120, 5.5], [3300, 120, 6.0], [4200, 120, 6.0],
				[4900, 120, 6.0], [5400, 120, 6.0], [6400, 120, 5.5], [7145, 90, 5.0]],
	},
]


## Startpositionen der Abschnitte; der letzte Eintrag ist die Gesamtlänge.
static func starts_of(sections: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var a := 0.0
	out.append(a)
	for sec in sections:
		a += float(sec[0])
		out.append(a)
	return out


static func _index(starts: PackedFloat32Array, n: int, s: float) -> int:
	for i in n:
		if s < starts[i + 1]:
			return i
	return n - 1


## Kurvenstärke (-1..1) an der Streckenposition s.
static func curve_val(sections: Array, starts: PackedFloat32Array, s: float) -> float:
	var n := sections.size()
	if s <= 0.0:
		return 0.0
	for j in range(1, n + 1):
		var b := starts[j]
		if absf(s - b) < BLEND:
			var v0 := float(sections[j - 1][1])
			var v1 := 0.0 if j >= n else float(sections[j][1])   # hinter dem Ziel geht es geradeaus
			return lerpf(v0, v1, smoothstep(b - BLEND, b + BLEND, s))
	if s >= starts[n]:
		return 0.0
	return float(sections[_index(starts, n, s)][1])


## Höhe der Straße an der Streckenposition s.
static func height_val(sections: Array, starts: PackedFloat32Array, s: float) -> float:
	var n := sections.size()
	if s <= 0.0:
		return 0.0
	if s >= starts[n]:
		return float(sections[n - 1][2])
	var i := _index(starts, n, s)
	var h0 := 0.0 if i == 0 else float(sections[i - 1][2])
	var h1 := float(sections[i][2])
	var t := (s - starts[i]) / (starts[i + 1] - starts[i])
	return lerpf(h0, h1, smoothstep(0.0, 1.0, t))


static func traffic_at(sections: Array, starts: PackedFloat32Array, s: float) -> float:
	var n := sections.size()
	return float(sections[_index(starts, n, maxf(s, 0.0))][3])


## Positionen der Checkpoints (ohne Ziel).
static func checkpoints(track: Dictionary, total: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var every := float(track["cp_every"])
	var s := every
	while s < total - 200.0:
		out.append(s)
		s += every
	return out


## Zeitbonus an einem Checkpoint (Sekunden): spätere Etappen geben weniger, mindestens die Hälfte.
static func checkpoint_bonus(base: float, time_factor: float, cp_done: int) -> float:
	return base * time_factor * maxf(0.5, 1.0 - 0.03 * float(cp_done - 1))


## Schwierigkeit entlang der Strecke (0 = leicht, über 1 = sehr schwer): linear von "d0" nach "d1".
static func difficulty(track: Dictionary, distance: float, total: float) -> float:
	var p := clampf(distance / maxf(total, 1.0), 0.0, 1.0)
	return lerpf(float(track["d0"]), float(track["d1"]), p)


static func format_time(t: float) -> String:
	var m := int(t / 60.0)
	return "%d:%04.1f" % [m, t - 60.0 * float(m)]


# ---------------------------------------------------------------- Bestzeiten
## Bestzeit, Punkte und Sterne zählen je Schwierigkeitsstufe getrennt ("strecke_<id>_<stufe>").
## Ältere Ergebnisse ohne Stufe stammen aus der früheren, leichteren Balance und gelten für "Leicht".
const LEVEL_KEYS := ["leicht", "normal", "schwer"]


static func result_section(id: String, level: int = -1) -> String:
	if level < 0:
		level = Difficulty.level
	return "strecke_%s_%s" % [id, LEVEL_KEYS[clampi(level, 0, LEVEL_KEYS.size() - 1)]]


static func load_result(id: String, level: int = -1) -> Dictionary:
	Difficulty.ensure()
	if level < 0:
		level = Difficulty.level
	var cf := ConfigFile.new()
	var out := {"time": 0.0, "score": 0, "stars": 0}
	if cf.load(SAVE_PATH) == OK:
		var sec := result_section(id, level)
		if not cf.has_section(sec) and level == 0:
			sec = "strecke_" + id   # alte Ergebnisse (vor den Stufen)
		out["time"] = float(cf.get_value(sec, "bestzeit", 0.0))
		out["score"] = int(cf.get_value(sec, "punkte", 0))
		out["stars"] = int(cf.get_value(sec, "sterne", 0))
	return out


## Speichert Ergebnis (in der aktuellen Stufe); gibt zurück, ob es eine neue Bestzeit ist (nur bei erreichtem Ziel).
static func save_result(id: String, time: float, score: int, stars: int, finished: bool) -> bool:
	Difficulty.ensure()
	var old := load_result(id)
	var cf := ConfigFile.new()
	cf.load(SAVE_PATH)
	var sec := result_section(id)
	var new_time := false
	cf.set_value(sec, "bestzeit", float(old["time"]))
	cf.set_value(sec, "punkte", int(old["score"]))
	cf.set_value(sec, "sterne", int(old["stars"]))
	if finished and (float(old["time"]) <= 0.0 or time < float(old["time"])):
		cf.set_value(sec, "bestzeit", time)
		new_time = true
	if score > int(old["score"]):
		cf.set_value(sec, "punkte", score)
	if stars > int(old["stars"]):
		cf.set_value(sec, "sterne", stars)
	cf.save(SAVE_PATH)
	return new_time


## Löscht Bestzeit, Punkte und Sterne einer Strecke (in der aktuellen Stufe).
static func reset_result(id: String) -> void:
	Difficulty.ensure()
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) == OK:
		for sec in [result_section(id)] + (["strecke_" + id] if Difficulty.level == 0 else []):
			if cf.has_section(sec):
				cf.erase_section(sec)
		cf.save(SAVE_PATH)
