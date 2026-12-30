// The screenshot library: made-up titles, each with a scene the artwork is drawn from.

/** A title as its artwork's files are named: "The Salt Road" is "the-salt-road". */
export const slug = (s) => s.toLowerCase().replace(/[^a-z0-9]+/g, "-");

// A film's or show's files are 1080p H.264 in 5.1 unless it says otherwise: [uhd] is 4K HEVC in HDR10, [sound] 7.1
// adds a FLAC track, [commentary] and [dub] one more, and [versions] a 4K file beside the 1080p one. [score] is its
// rating out of 10, and [lines] its subtitles, by language.
export const movies = [
  { title: "Northern Lights", year: 2024, scene: "aurora", genres: ["Drama", "Adventure"], rating: "PG-13", minutes: 118,
    tagline: "Some journeys only begin in the dark.", summary: "A glaciologist returns to the Arctic station where her father vanished, and follows the lights north through one long winter night.",
    score: 8.1, uhd: true, sound: 7.1, commentary: true,
    chapters: ["The Last Flight In", "Station Four", "Her Father's Room", "Magnetic North", "The Long Dark", "Under the Ice", "What the Lights Said", "Sunrise"],
    lines: {
      eng: ["You came all this way for a light in the sky?", "He wrote that the ice was singing.", "Turn off your lamp. Now look up.", "Nobody winters here by accident.", "If I'm not back by morning, don't follow me.", "It isn't north we're walking. It's back."],
      fra: ["Tu as fait tout ce chemin pour une lueur dans le ciel ?", "Il écrivait que la glace chantait.", "Éteins ta lampe. Maintenant, lève les yeux.", "Personne ne passe l'hiver ici par hasard.", "Si je ne suis pas rentrée au matin, ne me suis pas.", "Ce n'est pas vers le nord qu'on marche. C'est vers le passé."],
      spa: ["¿Has venido hasta aquí por una luz en el cielo?", "Escribió que el hielo cantaba.", "Apaga la linterna. Ahora mira arriba.", "Nadie pasa aquí el invierno por casualidad.", "Si no vuelvo por la mañana, no me sigas.", "No caminamos hacia el norte. Volvemos."],
    } },
  { title: "The Last Lighthouse", year: 2023, scene: "lighthouse", genres: ["Mystery", "Drama"], rating: "PG-13", minutes: 104,
    tagline: "Every light keeps a secret.", summary: "When the island's last keeper dies, his granddaughter arrives to close the lighthouse for good and finds the logbook he never let anyone read.",
    score: 7.6,
    chapters: ["The Ferry", "One Hundred and Twelve Steps", "The Logbook", "Lamp Room", "A Ship That Wasn't There", "The Keeper's Debt", "Lights Out"],
    lines: { eng: ["He lit it every night for fifty-one years.", "There's a page missing. No, there's a year missing.", "The mainland can have the key. Not the book.", "Who were you signaling to?", "Leave it burning. Just once more."] } },
  { title: "Neon Rain", year: 2025, scene: "city", genres: ["Science Fiction", "Thriller"], rating: "R", minutes: 127,
    tagline: "The city never sleeps. Neither does she.", summary: "A courier with a stolen memory chip has one night to cross a flooded megacity before the people who want it back find her.",
    score: 7.8, uhd: true, sound: 7.1, commentary: true,
    chapters: ["Pickup", "Low Water", "The Market Under the Market", "Dead Drop", "Forty-One Floors", "Signal and Noise", "High Ground", "Delivery"],
    lines: {
      eng: ["You've got until the water reaches the ninth floor.", "I carry it. I don't open it.", "Everyone in this city is selling yesterday.", "Whose memory is this?", "Take the roofs. The streets are gone.", "I was never the courier, was I?"],
      fra: ["Tu as jusqu'à ce que l'eau atteigne le neuvième étage.", "Je le transporte. Je ne l'ouvre pas.", "Dans cette ville, tout le monde vend hier.", "À qui est ce souvenir ?", "Passe par les toits. Les rues ont disparu.", "Je n'ai jamais été la coursière, pas vrai ?"],
      spa: ["Tienes hasta que el agua llegue al noveno piso.", "Yo lo llevo. No lo abro.", "En esta ciudad todos venden el ayer.", "¿De quién es este recuerdo?", "Ve por los tejados. Las calles ya no están.", "Nunca fui la mensajera, ¿verdad?"],
    } },
  { title: "Saltwater", year: 2022, scene: "waves", genres: ["Drama"], rating: "PG", minutes: 96,
    tagline: "Home is where the tide brings you.", summary: "Two estranged brothers inherit their mother's fishing boat and spend one last season at sea deciding whether to sell it.",
    score: 7.2,
    chapters: ["The Will", "Out Past the Breakwater", "Bad Ice", "Two Bunks", "The Offer", "Last Haul"],
    lines: { eng: ["She left it to both of us. That was the joke.", "You still tie that knot wrong.", "One season. Then we sell.", "The sea doesn't care who's right.", "Mind the line. Mind the line!"] } },
  { title: "Red Desert", year: 2021, scene: "dunes", genres: ["Adventure"], rating: "PG-13", minutes: 112,
    tagline: "Nine hundred miles. One canteen.", summary: "Stranded after a rally crash, a navigator and the rival she never liked must walk out of the desert together.",
    score: 7.4, uhd: true,
    chapters: ["Stage Nine", "The Roll", "One Canteen", "Night Walking", "Salt Flat", "The Well", "Tire Tracks"],
    lines: { eng: ["The map says there's a road.", "The map is from 1961.", "Small sips. Don't argue, drink.", "We walk when the sun's down.", "You were a terrible rival, you know that?"] } },
  { title: "Paper Moons", year: 2024, scene: "paper", genres: ["Animation", "Family"], rating: "G", minutes: 88,
    tagline: "Fold your way home.", summary: "A girl who folds paper animals discovers that the ones she makes at night come alive, and that they want to take her somewhere.",
    score: 8.0, dub: true,
    chapters: ["Fold One", "The Crane at the Window", "A Boat Made of Homework", "The Scissor King", "Rain", "A Thousand and One", "Home"],
    lines: {
      eng: ["If you fold it at night, it wakes up.", "Hold on to my wing!", "Paper can't swim, silly.", "We need a bigger sheet of paper.", "Don't be sad. You can always make me again."],
      fra: ["Si tu le plies la nuit, il se réveille.", "Accroche-toi à mon aile !", "Le papier, ça ne nage pas, voyons.", "Il nous faut une plus grande feuille.", "Ne sois pas triste. Tu pourras toujours me refaire."],
    } },
  { title: "Signal Lost", year: 2023, scene: "tower", genres: ["Science Fiction", "Mystery"], rating: "PG-13", minutes: 109,
    tagline: "Something out there is answering.", summary: "A radio astronomer at a remote array picks up a signal that repeats her own voice, recorded tomorrow.",
    score: 7.9, sound: 7.1,
    chapters: ["Quiet Zone", "Dish Seven", "Playback", "Twenty-Six Hours", "The Technician", "Interference", "Say It First"],
    lines: { eng: ["That's not an echo. Echoes come after.", "Play it again. Slower.", "I haven't said that yet.", "What time is it where you are?", "If I don't record it, does it still arrive?"] } },
  { title: "Golden Hour", year: 2025, scene: "fields", genres: ["Romance", "Comedy"], rating: "PG-13", minutes: 101,
    tagline: "Love is all about the timing.", summary: "A wedding photographer who only shoots at sunset meets the one groom who keeps running late.",
    score: 6.9,
    chapters: ["Eleven Minutes of Light", "The Late Groom", "Second Shooter", "Rain Plan", "The Wrong Vineyard", "Magic Hour"],
    lines: { eng: ["You have eleven minutes. Smile.", "I'm not late. The sun's early.", "Nobody cries at the rehearsal.", "You only ever photograph the ending.", "Stay there. Don't move. That's the one."] } },
  { title: "Deep Blue", year: 2022, scene: "underwater", genres: ["Documentary"], rating: "G", minutes: 92,
    tagline: "Ninety percent of the ocean is still a mystery.", summary: "A year with the divers and scientists mapping the deepest reef walls of the Pacific, and the creatures no one had filmed before.",
    score: 8.4, uhd: true, sound: 7.1,
    chapters: ["Sunlight Zone", "The Wall", "Twilight", "Lights of Their Own", "Pressure", "Three Thousand Meters", "Coming Up"],
    lines: { eng: ["At two hundred meters, red is the first color to go.", "No one has ever seen this animal alive.", "Everything down here carries its own light.", "We have forty minutes of air and one good camera.", "The reef remembers every storm."] } },
  { title: "The Night Train", year: 2024, scene: "train", genres: ["Thriller", "Mystery"], rating: "PG-13", minutes: 115,
    tagline: "Eleven passengers. Ten tickets.", summary: "On the last sleeper train across the mountains, a conductor realizes one passenger boarded without ever getting on.",
    score: 7.7, versions: true,
    chapters: ["Platform Two", "Tickets, Please", "The Dining Car", "Compartment Six", "Tunnel", "The Eleventh Passenger", "Border", "Last Stop"],
    lines: {
      eng: ["Ten tickets. Count the passengers again.", "The doors have been locked since the border.", "He was in the dining car. We all saw him.", "Which of you hasn't slept?", "This train doesn't stop here.", "It does tonight."],
      fra: ["Dix billets. Recomptez les passagers.", "Les portes sont verrouillées depuis la frontière.", "Il était au wagon-restaurant. On l'a tous vu.", "Lequel d'entre vous n'a pas dormi ?", "Ce train ne s'arrête pas ici.", "Ce soir, si."],
    } },
  { title: "Wildflower", year: 2023, scene: "flowers", genres: ["Comedy", "Drama"], rating: "PG", minutes: 99,
    tagline: "Bloom where you're planted.", summary: "A burnt-out chef inherits a failing flower farm and a stubborn goat, and finds out she's better at one of them than the other.",
    score: 7.1,
    chapters: ["Burnt Butter", "Forty Acres", "The Goat", "First Frost", "Market Day", "Second Bloom"],
    lines: { eng: ["Nobody told me there was a goat.", "You can't sauté a tulip.", "They're weeds until someone buys them.", "Chef? She's eating the invoices.", "Turns out I'm good at waiting."] } },
  { title: "Orbit", year: 2025, scene: "planet", genres: ["Science Fiction", "Adventure"], rating: "PG-13", minutes: 134,
    tagline: "Gravity always wins. Almost.", summary: "When a supply ship misses its window, a crew of three has to slingshot around a gas giant to make it home.",
    score: 8.2, uhd: true, sound: 7.1,
    chapters: ["Missed Window", "Three Seats", "The Arithmetic", "Perijove", "Radio Silence", "Slingshot", "The Long Way Home"],
    lines: {
      eng: ["We missed it by four seconds.", "There's another way home. You won't like it.", "How close is close?", "Nobody has ever gone this deep and come back.", "Burn on my mark.", "Tell them we took the scenic route."],
      fra: ["On l'a ratée de quatre secondes.", "Il y a un autre chemin. Il ne va pas te plaire.", "Près comment ?", "Personne n'est jamais descendu aussi bas et revenu.", "Allumage à mon signal.", "Dis-leur qu'on a pris la route panoramique."],
      spa: ["La perdimos por cuatro segundos.", "Hay otra forma de volver. No te va a gustar.", "¿Cómo de cerca?", "Nadie ha bajado tanto y ha vuelto.", "Encendido a mi señal.", "Diles que fuimos por la ruta panorámica."],
    } },
];

export const shows = [
  { title: "Harbor Town", year: 2023, scene: "harbor", genres: ["Drama"], rating: "TV-14",
    summary: "In a fishing town where everyone knows everyone, a new harbormaster starts asking about the night the old pier burned.",
    score: 8.0,
    lines: { eng: ["The records stop the night of the fire.", "In this town, everybody's somebody's cousin.", "Two boats went out. One came back.", "You don't ask about the pier.", "I'm not asking the town. I'm asking you."] },
    seasons: [[
      ["Low Tide", "Mara takes over the harbor office and finds the records from the fire missing."],
      ["Knots", "A storm keeps the fleet ashore, and old grudges come out at the pub."],
      ["The Pier", "Mara finds a witness who saw two boats leave the night of the fire."],
      ["Fog Warning", "A trawler goes missing in the fog, and the town turns on its newest arrival."],
      ["Ballast", "Jonah finally tells Mara what his father kept in the boathouse."],
      ["High Water", "The spring tide floods the harbor, and the truth about the fire comes in with it."],
    ]] },
  { title: "Starfall", year: 2024, scene: "meteors", genres: ["Science Fiction", "Drama"], rating: "TV-14",
    summary: "The crew of a colony ship wakes three hundred years early to find their destination already settled, by someone who knows their names.",
    score: 8.6,
    lines: { eng: ["We're three hundred years early.", "Someone left the lights on for us.", "How do you know my name?", "Those are our logs. In someone else's hand.", "Then who's flying the other ship?"] },
    seasons: [[
      ["Wake", "The crew of the Meridian wake from cryosleep to an alarm no one set."],
      ["First Light", "A shuttle lands on the planet and finds a city lit up for their arrival."],
      ["Names", "The settlers greet each crew member by name, and Captain Osei wants to know how."],
      ["The Archive", "Iris breaks into the settlement's archive and finds the Meridian's own logs."],
      ["Drift", "Half the crew want to stay. The other half want to steal the ship back."],
    ], [
      ["Second Sun", "A year on, a second ship appears in orbit, and it is also called the Meridian."],
      ["Mirror", "Osei meets the captain of the other Meridian, who has her face."],
      ["Ghost Signal", "The archive starts sending messages addressed to the crew's descendants."],
      ["Landfall", "Both crews must decide which of them gets to stay."],
    ]] },
  { title: "The Glasshouse", year: 2022, scene: "glasshouse", genres: ["Mystery", "Drama"], rating: "TV-14",
    summary: "A botanist inherits a Victorian glasshouse full of plants that shouldn't exist, and a family that wants it burned down.",
    score: 7.5,
    lines: { eng: ["Your aunt never let anyone in the east wing.", "That species has been extinct since 1840.", "It's not Latin. It's an address.", "Don't touch the white ones.", "It only opens when no one's watching."] },
    seasons: [[
      ["Seedling", "Eleanor arrives at Ashcombe to catalog her late aunt's collection."],
      ["Root and Branch", "A plant in the east wing flowers overnight, and the gardener quits."],
      ["Cuttings", "Eleanor finds her aunt's notebooks, written in a cipher of Latin plant names."],
      ["Graft", "Cousin Edmund makes an offer for the house, and a second offer no one could refuse."],
      ["Night Bloom", "Something in the glasshouse only opens in the dark, and Eleanor stays to watch."],
    ]] },
  { title: "Wild Coast", year: 2025, scene: "cliffs", genres: ["Documentary"], rating: "TV-G",
    summary: "A year on the wildest stretch of coastline in the world, from the seal nurseries of winter to the orca hunts of summer.",
    score: 8.8, uhd: true,
    lines: { eng: ["Every autumn, they come back to this one beach.", "The pup has three weeks to learn to swim.", "A million birds, and each knows its own ledge.", "The kelp grows half a meter a day.", "The orcas have been here before. They remember."] },
    seasons: [[
      ["Winter Shores", "Gray seals give birth on beaches battered by Atlantic storms."],
      ["Cliff Cities", "A million seabirds return to the same ledges every spring."],
      ["Kelp Forest", "Below the waves, otters and urchins fight over a forest that grows half a meter a day."],
      ["Hunters", "Orca pods arrive for the summer, and they've learned a new trick."],
    ]] },
];

// Music: each track is [name, seconds]. An artist's picture is another view of the first album's scene.
export const artists = [
  { name: "Low Harbor", summary: "A four-piece from a town with one traffic light and two shipyards. They record in an old net loft, with the doors open when the weather allows.",
    albums: [
      { title: "Tidal Memory", year: 2023, scene: "album-tide", genre: "Post-Rock", format: "flac",
        summary: "Recorded over one winter between high tides, when the loft was quiet enough. The rain on “Slack Water” is real.",
        tracks: [["Ebb", 164], ["Lantern Fish", 251], ["The Long Pier", 318], ["Slack Water", 287], ["Undertow", 402], ["Harbor Lights, Off", 226], ["What the Net Brought Up", 341], ["Tidal Memory", 489], ["Flood", 178]] },
      { title: "Glass Weather", year: 2025, scene: "album-glass", genre: "Post-Rock", format: "flac",
        summary: "The second record, louder and brighter than the first: eight songs about storms seen from indoors.",
        tracks: [["Barometer", 142], ["Glass Weather", 334], ["First Drops", 263], ["Window Seat", 298], ["Pressure Falling", 371], ["Hail on the Greenhouse", 244], ["The Eye", 417], ["Clearing", 309]] },
    ] },
  { name: "Ada Vale", summary: "Ada Vale writes on a borrowed synthesizer, late, with headphones on. Two albums in, she still hasn't given it back.",
    albums: [
      { title: "Night Swim", year: 2022, scene: "album-swim", genre: "Electronic", format: "m4a",
        summary: "Ten songs for the drive home after the pool has closed.",
        tracks: [["Deep End", 208], ["Night Swim", 236], ["Chlorine", 194], ["Lane Four", 221], ["Hold Your Breath", 253], ["Underwater Radio", 187], ["Blue Tile", 242], ["Lifeguard", 215], ["Towel Over Shoulders", 176], ["Pool Lights Out", 298]] },
      { title: "Satellites", year: 2024, scene: "album-satellites", genre: "Electronic", format: "m4a",
        summary: "Long-distance songs: every one of them is addressed to someone in another time zone.",
        tracks: [["Uplink", 131], ["Satellites", 247], ["Four Hours Ahead", 229], ["Dish", 203], ["Static, Then You", 261], ["Low Orbit", 238], ["Geostationary", 284], ["Delay", 196], ["Goodnight, Good Morning", 312]] },
    ] },
  { name: "The Marigolds", summary: "Three sisters, one upright piano and a porch. The Marigolds sing the way families argue: all at once, and in tune.",
    albums: [
      { title: "Copper Sun", year: 2021, scene: "album-copper", genre: "Folk", format: "flac",
        summary: "The debut, made in nine days at the end of a hot August.",
        tracks: [["Porch Light", 187], ["Copper Sun", 224], ["Dry Creek", 201], ["Mother's Good Scissors", 239], ["Hay Fever", 156], ["Three-Part Goodbye", 268], ["Tin Roof", 193], ["August, Again", 277]] },
      { title: "Slow Orchard", year: 2024, scene: "album-orchard", genre: "Folk", format: "flac",
        summary: "Songs about waiting for things to grow, written over three harvests.",
        tracks: [["Bare Branches", 172], ["Grafted", 218], ["Slow Orchard", 256], ["Windfall", 189], ["The Ladder", 233], ["Bees in the Wall", 204], ["Cider", 161], ["Last Row", 247], ["Leave Some for the Birds", 291]] },
    ] },
];

// Audiobooks: the chapters share a book's length out unevenly, as real ones do.
export const books = [
  { title: "The Salt Road", author: "Ines Calloway", series: "The Salt Road", index: 1, year: 2021, scene: "book-salt", narrators: ["Maren Holloway"], genre: "Fantasy", minutes: 684,
    summary: "For three hundred years the caravans have carried salt across the white desert, and never once asked who buried the road beneath it. Teodora Asch, a mapmaker's apprentice with a debt to pay, signs on for a single crossing. Then the wind uncovers a milestone that isn't on any map.",
    chapters: ["Prologue: White Ground", "The Weighing House", "A Debt in Two Hands", "The Caravan Master", "First Water", "Milestone", "What the Wind Uncovers", "The Mapmaker's Lie", "Salt Fever", "The Buried Inn", "Tolls", "A City with No Doors", "The Road Beneath", "Last Water", "The Weight of It", "Epilogue: Rain"] },
  { title: "The Glass Harbor", author: "Ines Calloway", series: "The Salt Road", index: 2, year: 2023, scene: "book-harbor", narrators: ["Maren Holloway"], genre: "Fantasy", minutes: 741,
    summary: "The road ends at the sea, in a harbor where the water has not moved in a century. Teodora has the only map that shows how it stopped, and every captain in the city wants to be the one to start it again. The second book of The Salt Road.",
    chapters: ["Prologue: Still Water", "The Harbormaster's Daughter", "Ships in Glass", "The Price of a Chart", "Nine Captains", "Low Bells", "A Room Below the Tide", "The Forger", "Cracks", "The Night Market", "What the Divers Saw", "Three True Maps", "Mutiny on Dry Land", "The First Wave", "Breakwater", "Open Sea", "Epilogue: Landfall"] },
  { title: "Small Hours", author: "Tomas Reyes", year: 2024, scene: "book-hours", narrators: ["Julian Ferrow", "Nadia Quill"], genre: "Literary Fiction", minutes: 402,
    summary: "One night in an all-night diner, told hour by hour by the people who come through its door: a nurse between shifts, a man who has missed the last train on purpose, two strangers with the same coat, and the cook who has heard it all before.",
    chapters: ["Eleven", "Midnight", "One", "Two", "Three", "Four", "Five", "Six"] },
  { title: "A Field Guide to Falling Stars", author: "June Abara", year: 2022, scene: "book-stars", narrators: ["June Abara"], genre: "Nature", minutes: 517,
    summary: "A year of meteor showers, from the Quadrantids of January to the Geminids of December, by an astronomer who has watched every one of them from the same field. Part almanac, part memoir, with everything you need to know to go outside and look up.",
    chapters: ["Before You Go Out", "January: Quadrantids", "April: Lyrids", "May: Eta Aquariids", "June: The Quiet Month", "July: Delta Aquariids", "August: Perseids", "October: Orionids", "November: Leonids", "December: Geminids", "The Field in Daylight"] },
];

// Collections, by library kind: hand-picked ones list their titles, smart ones the filter that fills them.
export const collections = {
  movies: [
    { title: "Under Open Skies", summary: "Films to watch with the lights off.", titles: ["Northern Lights", "Orbit", "Signal Lost", "Red Desert"], home: true, category: "House favorites" },
    { title: "By the Water", summary: "Tides, reefs and the people who can't leave them.", titles: ["Saltwater", "The Last Lighthouse", "Deep Blue"], category: "House favorites" },
    { title: "Mysteries to Solve", summary: "Every mystery nobody has finished yet.", filter: "genre=Mystery&unwatched=1&sort=rating:desc", icon: "fingerprint", color: "violet", category: "House favorites" },
    { title: "4K HDR", summary: "The best the TV can do.", filter: "resolution=4k&dynamicRange=hdr&sort=year:desc", icon: "sparkles", color: "amber", category: "House favorites" },
  ],
  shows: [
    { title: "Slow Burns", summary: "Small places, long memories.", titles: ["Harbor Town", "The Glasshouse"], category: "House favorites" },
  ],
};

// Playlists: films and episodes ("Show: Episode") in one, tracks in the other.
export const playlists = [
  { title: "Rainy Sunday", kind: "video", items: ["Paper Moons", "Wildflower", "Wild Coast: Cliff Cities", "The Night Train"] },
  { title: "After Midnight", kind: "audio", items: ["Night Swim", "Slack Water", "Low Orbit", "Window Seat", "Underwater Radio", "Last Row", "Harbor Lights, Off", "Geostationary", "Leave Some for the Birds", "Pool Lights Out"] },
];

// The household. Alex, the administrator, comes from the first-run setup.
export const profiles = {
  alex: { name: "Alex", color: "#38bdf8" },
  sam: { name: "Sam", color: "#f59e0b" },
  mia: { name: "Mia", color: "#f472b6", max_age: 10 },
};
