class_name StoryTable

## "The Quiet Reef" as data. A step ends when every event in `need` has
## happened that many times. Scenes, dialogue and clues hang off the steps, so
## nothing else in the game decides what comes next.
##
## Events: talk:<who>, find:<spot>, photo:<species or subject>, photo:any,
## enter:<scene>, buddy, board, dive, night, net_lifted, finale.
##
## Dialogue: a plain line belongs to the person Khem is talking to. "K:" is
## Khem, "B:" his dive buddy, "R:" Uncle Ravi, "S:" Dr. Sorn, "-" narration.
## "[ravi=tell]" in front keeps a line for players who made that choice.

const NAMES := {
	"khem": "Khem", "sorn": "Dr. Sorn", "sun": "Sun", "wut": "Wut", "taro": "Taro",
	"aunty": "Aunty Som", "fisher": "Uncle Ravi", "tourist": "Mali", "diver": "Chai",
	"bartender": "Nong", "boatman": "Captain Decha", "chef": "Lung Kit",
	"pirate": "Captain Preecha", "beam": "Beam",
}

const CHAPTERS := [
	"First Day in Banhad Bay", "The Quiet Reef", "What the Town Knows",
	"The Glow", "The Rung Arun", "What We Owe the Sea",
]

const MAIN := [
	{
		"id": "meet_sorn", "chapter": 0, "need": {"talk:sorn": 1},
		"goal": "Meet Dr. Sorn in the Research Center",
		"clue": "empty_reef",
		"talk": {"sorn": [
			"You must be Khem. Sit down before the heat does it for you.",
			"K: Thank you, Dr. Sorn. Your letter said reef survey. It didn't say why the hurry.",
			"Every January I count the fish on our house reef. Three years ago I counted 412.",
			"Last year, 260. This year I ran out of fish before I ran out of air.",
			"K: Disease? Warm water?",
			"The coral isn't bleached and it isn't sick. The fish are simply not there. I'd like a second pair of eyes.",
			"One rule here: nobody dives alone. Ask Sun, Wut or Taro to be your buddy.",
		]},
	},
	{
		"id": "buddy", "chapter": 0, "need": {"buddy": 1},
		"goal": "Ask Sun, Wut or Taro to be your dive buddy",
		"talk": {"sorn": [
			"Sun knows engines, Wut knows fish, Taro knows cameras. You can't choose badly.",
		]},
	},
	{
		"id": "ride", "chapter": 1, "need": {"board": 1},
		"goal": "Take the jet ski at the end of the pier",
		"talk": {"sorn": [
			"The jet ski is at the end of the pier. Look for the orange buoy, that's the house reef.",
		], "fisher": [
			"Going out? The orange buoy, then. That's as far as you need to go.",
		]},
	},
	{
		"id": "dive", "chapter": 1, "need": {"dive": 1},
		"goal": "Ride to the orange buoy and dive",
	},
	{
		"id": "survey", "chapter": 1, "need": {"photo:any": 3},
		"goal": "Photograph animals for the count",
		"hint": "Right mouse button raises the phone. Tap Camera, aim, left click.",
	},
	{
		"id": "strand", "chapter": 1, "need": {"find:twine": 1},
		"goal": "Look at the green strands on the coral below the buoy",
		"clue": "twine",
	},
	{
		"id": "report", "chapter": 1, "need": {"talk:sorn": 1}, "by_phone": true,
		"goal": "Tell Dr. Sorn what you found, by phone or in person",
		"talk": {"sorn": [
			"K: The coral is alive, but I had to look for the fish. And this was wrapped around a branch.",
			"Polyethylene twine. From a fishing net. It doesn't rot, and it never stops fishing.",
			"But one scrap doesn't empty a reef. Somewhere there is more of it.",
			"K: Where do I start?",
			"Not with me. Ask the people who look at this water every day: Aunty Som, Nong, that pirate, the visitor with the camera. And Ravi. Especially Ravi.",
		]},
	},
	{
		"id": "ask_around", "chapter": 2,
		"need": {"talk:aunty": 1, "talk:bartender": 1, "talk:tourist": 1, "talk:pirate": 1, "talk:fisher": 1},
		"goal": "Ask around town what has changed",
		"clues": {"talk:aunty": "marked_fish", "talk:bartender": "light_keeps_time",
			"talk:tourist": "long_exposure", "talk:pirate": "real_wreck", "talk:fisher": "ravi_quiet"},
		"talk": {
			"aunty": [
				"K: Aunty Som, has anything changed about the fish you buy?",
				"Changed? Look at this snapper. See the thin lines behind the gills, as if somebody drew on it with a pen?",
				"Net marks. But the boats that sell to me use hook and line. I ask them, and nobody knows.",
				"I won't sell a fish with a question in it, dear.",
			],
			"bartender": [
				"K: Nong, you're awake when the rest of us sleep. Seen anything odd on the water?",
				"The blue light? Sure. Half my guests think I put something in the cocktails.",
				"It's out past the buoy, and not all night. It starts when the tide turns.",
				"K: Always in the same place?",
				"The same place, every night. You could set a clock by it.",
			],
			"tourist": [
				"K: Mali, somebody told me you take pictures at night.",
				"Thirty-second exposures, from the pier! Look at this one. See the blue smudge? I thought my sensor was broken.",
				"But zoom in. It isn't a dot, it has edges. As if something big is moving underneath.",
				"Take a copy. Just put my name on it when you're famous.",
			],
			"pirate": [
				"Arrr! Ye seek the GHOST SHIP of Banhad Bay, lad? Two hundred baht, children half price!",
				"K: Captain. I'm not a tour group.",
				"Right. Sorry. Habit.",
				"There is a wreck out there. A wooden fishing boat, lost in the big storm two years ago. Everybody swam home, thank goodness.",
				"I tell people she glows because, well... she does. I have the place on an old chart somewhere.",
			],
			"fisher": [
				"K: Uncle Ravi, Dr. Sorn said I should ask you about the reef.",
				"Did he.",
				"Storms come, fish go. That's all there is to it.",
				"K: Do you know this twine?",
				"Everybody used that twine once. Excuse me. The tide won't wait.",
			],
			"sorn": [
				"Any news from town? People tell you more when you ask about their day first.",
			],
			"boatman": [
				"The reef? I sell boats, I don't count fish. And I'm busy at night, if that's your next question.",
			],
		},
	},
	{
		"id": "theory", "chapter": 2, "need": {"talk:buddy": 1},
		"goal": "Talk it over with your dive buddy",
		"talk": {"buddy": [
			"Fish with net marks. A light that keeps time. A wreck nobody visits.",
			"So what is it, Khem? What's glowing out there?",
		]},
		"ask": {"buddy": {
			"id": "theory",
			"options": [
				{"id": "ghost", "label": "The captain's ghost ship.",
					"reply": ["A ghost that reads the tide table? All right. Then we go and take its picture."]},
				{"id": "alive", "label": "Something alive. Plankton can glow.",
					"reply": ["Then it should flash when you stir the water. We can catch some in a jar and see."]},
				{"id": "lamps", "label": "Somebody working at night, with lamps.",
					"reply": ["Captain Decha does go out late. But lamps don't shine up from below. Let's look for ourselves."]},
			],
		}},
	},
	{
		"id": "nightfall", "chapter": 3, "need": {"night": 1},
		"goal": "Be on the pier after dark",
	},
	{
		"id": "glow", "chapter": 3, "need": {"photo:glow": 1},
		"goal": "Photograph the blue light past the buoy",
		"hint": "Raise the phone, tap Camera and scroll to zoom in.",
		"after": [
			"B: Straight edges. Mali was right, something is moving under it.",
			"K: And the water around it lights up. I want a sample.",
		],
	},
	{
		"id": "sample", "chapter": 3, "need": {"find:sample": 1},
		"goal": "Fill the sample jar at the end of the pier",
	},
	{
		"id": "microscope", "chapter": 3, "need": {"find:microscope": 1},
		"goal": "Look at the sample under the lab microscope",
		"clue": "sea_sparkle",
	},
	{
		"id": "chart", "chapter": 3, "need": {"talk:pirate": 1},
		"goal": "Ask Captain Preecha for his chart",
		"clue": "pencil_cross",
		"talk": {"pirate": [
			"K: Captain, I need the place of the wreck. The real one.",
			"Here. My father's chart. The pencil cross is hers.",
			"K: What was she called?",
			"She had a pretty name. I'd rather you read it yourself.",
			"And don't ask about her in front of old Ravi. That story isn't mine to tell. Mind the current, lad.",
		]},
	},
	{
		"id": "to_wreck", "chapter": 4, "need": {"enter:reef": 1},
		"goal": "Ride to the pencil cross, past the buoy, and dive",
		"talk": {"pirate": [
			"Past the orange buoy, to the right of the small island. I dropped a yellow marker there years ago.",
		]},
	},
	{
		"id": "net", "chapter": 4, "need": {"photo:net": 1},
		"goal": "Photograph what is moving on the wreck",
		"clue": "ghost_net",
		"after": [
			"K: A net. Thirty metres of it, breathing with the tide.",
			"B: A ghost net. Nobody hauls it in, so it just goes on catching.",
			"K: And every time the tide swings it, the plankton flashes. That's our ghost.",
		],
	},
	{
		"id": "turtle", "chapter": 4, "need": {"find:turtle": 1},
		"goal": "A green turtle is caught in the net. Swim to her",
	},
	{
		"id": "owner", "chapter": 4, "need": {"find:float": 1, "find:bow": 1},
		"goal": "Find out whose net this is",
		"clues": {"find:float": "carved_float", "find:bow": "rung_arun"},
	},
	{
		"id": "home", "chapter": 4, "need": {"enter:hub": 1},
		"goal": "Swim up to the marker and ride home",
	},
	{
		"id": "confession", "chapter": 5, "need": {"talk:fisher": 1},
		"goal": "Bring the float to Uncle Ravi on the pier",
		"clue": "ravis_story",
		"talk": {"fisher": [
			"K: I think this is yours, Uncle.",
			"...I carved it when my son learned to tie knots. There were sixty of them.",
			"The storm took her in one night. We swam. First I was glad to be alive. Then I was ashamed.",
			"I knew the net was still down there. Two years I've listened to them say the fish are gone, and I said nothing.",
			"K: You lost your boat, Uncle.",
			"And the bay lost its fish. What do I do, Khem?",
		]},
		"ask": {"fisher": {
			"id": "ravi",
			"options": [
				{"id": "tell", "label": "Tell the town yourself. I'll stand next to you.",
					"reply": ["My knees are shaking. All right. Before I change my mind."]},
				{"id": "quiet", "label": "Let me ask for help first. Nobody needs a name today.",
					"reply": ["You're kind. Ask them. And when it's done, I'll find the words."]},
			],
		}},
	},
	{
		"id": "gather", "chapter": 5,
		"need": {"talk:boatman": 1, "talk:diver": 1, "talk:bartender": 1},
		"goal": "Gather lift bags, cutters and hands",
		"talk": {
			"boatman": [
				"K: Captain Decha, people see you go out late.",
				"People gossip. I haul scrap. Dead engines, anchors, whatever falls off a boat. Somebody has to.",
				"K: Then you have lift bags.",
				"Four. Fill one with air and it takes a hundred kilos off the bottom.",
				"[ravi=tell] For Ravi? He taught me to swim. Take them all.",
				"[ravi=quiet] You won't say whose net it is. Good. I wouldn't either. Take them all.",
			],
			"diver": [
				"Line cutters, full tanks and gloves. Gloves, Khem. A net doesn't care whose fingers it holds.",
				"Clip a bag to all four corners first. Then air, a little at a time.",
				"A net that shoots up takes divers with it. Slow is safe.",
			],
			"bartender": [
				"Eleven volunteers and a cooler of soda. We'll pull it over the side and sort it for recycling.",
				"Half of them still hoped for a ghost. I said close enough.",
			],
			"fisher": [
				"[ravi=tell] I told Aunty Som. She hit me with a towel. Then she cried. Then she gave me lunch.",
				"[ravi=quiet] I'll be at the oars of the boat above you. That much I can do.",
			],
		},
	},
	{
		"id": "lift", "chapter": 5, "need": {"find:corner": 4},
		"goal": "Dive at the wreck and clip on the lift bags",
	},
	{
		"id": "evening", "chapter": 5, "need": {"night": 1},
		"goal": "Come to the pier after dark. Everybody will be there",
		"talk": {
			"fisher": ["You did it, Khem. Come to the pier tonight. I have something to say, and I want you there."],
			"aunty": ["Tonight, at the pier! I'm bringing mango. Everybody is coming."],
		},
	},
	{
		"id": "finale", "chapter": 5, "need": {"finale": 1},
		"goal": "Four weeks later",
	},
]

const SIDE := {
	"aunty": {
		"title": "Aunty Som's Morning Market run",
		"offer": [
			"You're like family now, dear. I promised mangoes to Lung Kit and to Nong, and my knees say no today.",
			"K: Give them here, Aunty. I'm walking that way.",
		],
		"steps": [
			{
				"id": "mango_run", "need": {"talk:chef": 1, "talk:bartender": 1},
				"goal": "Bring mangoes to Lung Kit and Nong",
				"talk": {
					"chef": ["K: Mangoes from Aunty Som.", "Still warm from the sun. She never forgets me. Tell her the sticky rice is on tonight."],
					"bartender": ["K: Mangoes, courtesy of Aunty Som.", "For the coconut cocktail! She won't take money, will she? Then tell her the first dance is hers."],
				},
			},
			{
				"id": "mango_thanks", "need": {"talk:aunty": 1},
				"goal": "Tell Aunty Som the mangoes arrived",
				"talk": {"aunty": ["K: Sticky rice tonight, and the first dance is yours.", "At my age! ...What time does it start?", "Here, dear. For your long legs."]},
				"give": {"mango": 3, "data": 20},
			},
		],
	},
	"tourist": {
		"title": "Mali's Photo Wishlist",
		"offer": [
			"Real friends get to see my wishlist. Parrotfish, emperor angelfish, sea turtle.",
			"I can't dive for them. I get seasick in the bath.",
			"K: Then I'll be your eyes down there.",
		],
		"steps": [
			{
				"id": "wishlist", "need": {"photo:parrotfish": 1, "photo:angelfish": 1, "photo:seaturtle": 1},
				"goal": "Photograph a parrotfish, an emperor angelfish and a sea turtle for Mali",
			},
			{
				"id": "wishlist_show", "need": {"talk:tourist": 1},
				"goal": "Show Mali the three photos",
				"talk": {"tourist": ["K: One parrotfish, one emperor, one very patient turtle.", "The turtle is looking straight at you! How did you get her to pose?", "K: I didn't chase her.", "That's the best photo tip I've ever had. Here, my spare light meter. You've earned it."]},
				"give": {"data": 40},
			},
		],
	},
	"bartender": {
		"title": "Nong's Beach Cleanup",
		"offer": [
			"Can I ask you something embarrassing? The beach is full of my guests' rubbish. Six pieces would already help.",
			"K: I'm walking there anyway.",
		],
		"steps": [
			{
				"id": "cleanup", "need": {"find:litter": 6},
				"goal": "Pick up litter along the beach for Nong",
			},
			{
				"id": "cleanup_done", "need": {"talk:bartender": 1},
				"goal": "Bring the litter bag to Nong",
				"talk": {"bartender": ["K: Six pieces. Two of them were straws.", "Mine are paper now. The old ones still come back with the tide to haunt me.", "Cold drinks for the cleaner!"]},
				"give": {"cocktail": 2, "data": 20},
			},
		],
	},
	"boatman": {
		"title": "Captain Decha's Salvage Run",
		"offer": [
			"Between friends? Three crates fell off my deck last week, near the docks.",
			"I'd rather nobody heard that a captain can't tie a knot.",
			"K: What knot?",
			"Exactly.",
		],
		"steps": [
			{
				"id": "salvage", "need": {"find:crate": 3},
				"goal": "Find Captain Decha's lost crates in the bay",
				"hint": "They went overboard near the docks. Suit up with V and dive.",
			},
			{
				"id": "salvage_done", "need": {"talk:boatman": 1},
				"goal": "Tell Captain Decha where the crates are",
				"talk": {"boatman": ["K: All three, between the docks. One has an octopus in it.", "Then two. I'm not evicting anybody.", "Fair's fair, partner. Your share."]},
				"give": {"data": 50},
			},
		],
	},
	"chef": {
		"title": "Lung Kit's Fresh Catch",
		"offer": [
			"You eat like a friend, so now you work like one. My sea grape baskets are on the docks. Three of them.",
			"K: For noodles? Anything.",
		],
		"steps": [
			{
				"id": "sea_grapes", "need": {"find:basket": 3},
				"goal": "Collect Lung Kit's sea grape baskets from the docks",
			},
			{
				"id": "sea_grapes_done", "need": {"talk:chef": 1},
				"goal": "Bring the sea grapes to Lung Kit",
				"talk": {"chef": ["K: Three baskets. This is your fresh catch?", "Sea grapes. They grow back in weeks, they clean the water, and no fish has to die for the salad.", "Until your reef is full again, that's my special of the day. Sit. Eat."]},
				"give": {"noodles": 2, "data": 20},
			},
		],
	},
	"diver": {
		"title": "Chai's Gear Trade-In",
		"offer": [
			"Somebody in this town uses my old tanks as decoration. Two of them. They're past their test date, and that's dangerous.",
			"K: I'll find them before somebody fills one.",
		],
		"steps": [
			{
				"id": "old_tanks", "need": {"find:tank": 2},
				"goal": "Find the two old tanks people use as decoration",
				"hint": "Chai thinks one is at the beach bar and one at the boat shop.",
			},
			{
				"id": "old_tanks_done", "need": {"talk:diver": 1},
				"goal": "Bring the old tanks to Chai",
				"talk": {"diver": ["K: One was a flower pot.", "A tank past its test date is a bomb with a handle. Flowers are the best job it ever had.", "Take a bigger one, tested last week. Twenty seconds more air."]},
				"give": {"air": 20},
			},
		],
	},
	"fisher": {
		"title": "Uncle Ravi's Lost Net",
		"offer": [
			"You ask good questions, lad. And then you wait for the answer. That's rare.",
			"I lost a net once. If you ever come across one... tell me first. Please.",
		],
		"steps": [
			{
				"id": "lost_net", "need": {"net_lifted": 1},
				"goal": "Uncle Ravi lost a net once. He won't say where",
				"give": {"data": 30},
			},
		],
	},
}

const CLUES := {
	"empty_reef": {"title": "The empty reef", "icon": "fish",
		"text": "Dr. Sorn counted 412 fish three years ago and 260 last year. This year there were hardly any. The coral is not bleached and not sick."},
	"twine": {"title": "Green twine", "icon": "net",
		"text": "Polyethylene net twine, wound around living coral below the buoy. It does not rot. Where is the rest of the net?"},
	"marked_fish": {"title": "Fish with pen lines", "icon": "fish",
		"text": "Aunty Som gets fish with thin net marks behind the gills. Her fishermen only use hook and line."},
	"light_keeps_time": {"title": "The light keeps time", "icon": "glow",
		"text": "Nong sees a blue light past the buoy when the tide turns. Every night in the same place."},
	"long_exposure": {"title": "Mali's long exposure", "icon": "photo",
		"text": "Thirty seconds from the pier. The blue light has edges, as if something big were moving underneath."},
	"real_wreck": {"title": "A real wreck", "icon": "wreck",
		"text": "A wooden fishing boat sank past the buoy in the storm two years ago. Everybody swam home. That is when the fish began to disappear."},
	"ravi_quiet": {"title": "Uncle Ravi went quiet", "icon": "person",
		"text": "He looked at the twine for a second too long. \"Everybody used that twine once.\""},
	"sea_sparkle": {"title": "Sea sparkle", "icon": "glow",
		"text": "Noctiluca scintillans, a plankton of a single cell. It flashes blue only when the water around it moves. Something large moves out there when the tide turns."},
	"pencil_cross": {"title": "The pencil cross", "icon": "map",
		"text": "Captain Preecha's chart shows the wreck past the buoy. Nobody speaks of her in front of Uncle Ravi."},
	"ghost_net": {"title": "Ghost net", "icon": "net",
		"text": "A lost fishing net, draped over the wreck. It has gone on catching fish for two years with nobody to empty it. The tide swings it, and the plankton flashes."},
	"carved_float": {"title": "A carved float", "icon": "float",
		"text": "A wooden net float with the Thai letter ร cut into it by hand. Children learn it as \"ror ruea\": R as in boat."},
	"rung_arun": {"title": "The name on the bow", "icon": "wreck",
		"text": "รุ่งอรุณ. Rung Arun, \"dawn\". Uncle Ravi's boat."},
	"ravis_story": {"title": "What Uncle Ravi said", "icon": "person",
		"text": "He lost his boat in the storm and was too ashamed to say that his net was still down there. He wants to put it right."},
}

## Things to look at or pick up. `at` names places the scene knows.
const SPOTS := {
	"twine": {"scene": "hub", "at": ["twine"], "prompt": "Look at the green strands",
		"model": "res://assets/props/clues/green_twine.glb", "height": 0.42,
		"lines": [
			"K: Twine. It has cut right through the skin of the coral.",
			"B: That isn't seaweed, that's fishing net. Bag it. Dr. Sorn will want to see this.",
		]},
	"sample": {"scene": "hub", "at": ["sample"], "prompt": "Fill the sample jar",
		"model": "res://assets/props/clues/sample_jar.glb", "height": 0.24,
		"lines": [
			"K: Look. It lights up when I stir, and goes dark when I stop.",
			"[theory=ghost] B: Shy sort of ghost.",
			"[theory=alive] B: So it is alive. One point to you.",
			"[theory=lamps] B: No lamps, then. Captain Decha is off the hook.",
			"B: The good microscope is on your desk. Come on.",
		]},
	"microscope": {"scene": "interior", "at": ["microscope"], "prompt": "Look through the microscope",
		"model": "res://assets/props/clues/sample_jar.glb", "height": 0.2,
		"lines": [
			"K: Little clear balloons, each with a tail. Hundreds of them.",
			"B: Noctiluca. Sea sparkle. One cell each, and it only flashes when something moves the water.",
			"K: So the light isn't the thing we're looking for. The light is touching it.",
			"B: Something big, that moves when the tide turns. Right where the pirate has his wreck.",
		]},
	"turtle": {"scene": "reef", "at": ["turtle"], "prompt": "Help the turtle",
		"lines": [
			"K: A green turtle. She's tired, but she's breathing. One flipper is wound tight.",
			"B: What do we do?",
		],
		"ask": {"id": "turtle", "options": [
			{"id": "cut", "label": "Cut her loose here, strand by strand.",
				"reply": [
					"B: I'll steady her shell. Slowly, and always cut away from the skin.",
					"K: Last one... there. Go on. Go and breathe.",
				]},
			{"id": "call", "label": "Free the net around her and call the rescue team.",
				"reply": [
					"B: Good. That flipper needs a vet. I'll bring her up, you make the call.",
					"K: Marine rescue, 1362? One green turtle, adult, front flipper. We're keeping her shaded and wet.",
				]},
		]}},
	"float": {"scene": "reef", "at": ["float"], "prompt": "Pick up the wooden float",
		"model": "res://assets/props/clues/carved_float.glb", "height": 0.2,
		"lines": [
			"K: A wooden float, carved by hand. There's a letter on it: ร.",
			"B: Ror ruea. R as in boat. My first school book said so.",
		]},
	"bow": {"scene": "reef", "at": ["bow"], "prompt": "Brush the weed off the bow",
		"lines": [
			"K: There's paint under here. รุ่ง... อรุณ. Rung Arun. It means dawn.",
			"B: I know that name. There's a photo of her above Aunty Som's stall.",
			"B: Khem. That's Uncle Ravi's boat.",
		]},
	"corner": {"scene": "reef", "at": ["corner_1", "corner_2", "corner_3", "corner_4"],
		"prompt": "Clip on a lift bag"},
	"litter": {"scene": "hub", "at": ["litter_1", "litter_2", "litter_3", "litter_4", "litter_5", "litter_6"],
		"prompt": "Pick up the litter", "model": "res://assets/props/clues/litter.glb", "height": 0.24},
	"crate": {"scene": "hub", "at": ["crate_1", "crate_2", "crate_3"], "prompt": "Mark the lost crate",
		"model": "res://assets/props/containers/wooden_crate.glb", "height": 0.7},
	"basket": {"scene": "hub", "at": ["basket_1", "basket_2", "basket_3"], "prompt": "Take the sea grape basket",
		"model": "res://assets/props/clues/sea_grape_basket.glb", "height": 0.42},
	"tank": {"scene": "hub", "at": ["tank_1", "tank_2"], "prompt": "Take the old tank",
		"model": "res://assets/props/clues/old_tank.glb", "height": 0.62},
}

## Things that are not animals but count as a photograph.
const SUBJECTS := {
	"glow": {"scene": "hub", "name": "The blue light", "reach": 150.0,
		"note": "Blue, below the surface, with edges. It moves like cloth."},
	"net": {"scene": "reef", "name": "A net on the wreck", "reach": 30.0,
		"note": "Green twine, the same as on the coral below the buoy."},
}

## What people say when the story does not need them, by chapter.
const SMALL_TALK := {
	"sorn": [
		[1, ["Good light today. Visibility must be twenty metres."]],
		[3, ["The plankton drifts through here in its season. We only see it when something stirs it."]],
		[4, ["A net on the wreck. Two years, and I counted fish a kilometre away from it."]],
		[6, ["Ninety-one fish this morning, and one very bossy parrotfish. Write that down."]],
	],
	"aunty": [
		[3, ["You look tired, dear. Night dives? Take a mango."]],
		[6, ["Look at this snapper. Not a mark on it! And Ravi carried the ice for me this morning."]],
	],
	"fisher": [
		[3, ["The tide turns at the same hour for all of us, lad."]],
		[6, ["I'm building a new boat. Small one. Hook and line only. She'll need a name.", "K: Dawn worked well the first time."]],
	],
	"tourist": [
		[3, ["Did my picture help? Tell me my picture helped!"]],
		[6, ["I was supposed to fly home two weeks ago. Don't tell my boss."]],
	],
	"bartender": [
		[3, ["The light's late tonight. No, wait. There it goes."]],
		[6, ["We strung the old floats over the bar as lamps. Ravi carved the numbers on them himself."]],
	],
	"pirate": [
		[4, ["Arrr. I mean: be careful, all right?"]],
		[6, ["New tour! \"The Net That Stopped Fishing\". Two hundred baht, and half of it goes to the turtles. Arrr!"]],
	],
	"boatman": [
		[6, ["Ravi's helping me in the yard on Thursdays. He talks now. He never stops talking."]],
	],
	"diver": [
		[6, ["Dive class on Saturday: how to report a lost net. Eighteen names on the list already."]],
	],
	"chef": [
		[6, ["Sea grapes stay on the menu. People ask for them now. Who would have thought?"]],
	],
}

const FINALE := {
	"opening": ["-: Four weeks later."],
	"ravi": [
		"[ravi=tell] R: You all know my story by now. I told it badly at the market, and nobody walked away.",
		"[ravi=quiet] R: Khem never told you whose net it was. I asked him to keep it quiet. It was mine.",
		"R: So this is only to say thank you. And that I'm sorry it took two years and a stranger.",
		"S: He isn't a stranger any more.",
	],
	"count": [
		"S: I counted again this morning. Ninety-one fish on the wreck alone. In January I had eleven.",
		"K: They came back that fast?",
		"S: They were never far. They only needed the door open.",
	],
	"turtle": [
		"[turtle=cut] B: There, by the last post! See the flipper? She has a scar like a bracelet.",
		"[turtle=call] B: There, by the last post! See the tag on her flipper? They let her go on Tuesday.",
		"K: Hello again.",
	],
	"closing": [
		"S: Your contract was for one month, Khem. Shall I tear it up?",
		"K: Not before you give me a pen.",
	],
	"credits": [
		"THE QUIET REEF",
		"Lost fishing nets keep catching for years. Sailors call them ghost nets.",
		"Sea sparkle is real. Move your hand through dark, warm water and look.",
		"Found a stranded or tangled sea animal in Thailand? Call 1362.",
		"Thank you for playing. Banhad Bay is still yours to explore.",
	],
}
