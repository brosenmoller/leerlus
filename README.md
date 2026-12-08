# Leerlus

**Leerlus** is a quiz app built for versatile and long-term studying. It is based on my frustrations with common solutions that either lack certain features, cost a lot of money or are riddled with ads. That is why this program is Free and Open Source.  

---

## Features

### Different Quiz Types
Leerlus supports eight different question formats:

- **Multiple Choice** - Pick the correct answer from a set of options
- **Typed Answer** - Type out the answer yourself for active recall
- **Flashcard** - Flip-style cards
- **Image Click** - Tap the correct area on an image to answer
- **Sorting** - Drag items into the correct order
- **Set** - Enter all correct answers from a group (order doesn't matter)
- **External** - A quiz you practise on another website or app; enter your score and Leerlus schedules it like any other question
- **Map** - Tap the named region on an offline map (see Map quizzes below)

#### Extra question features
- All questions support an image with occludable and highlightable areas
- All questions support inbuilt randomization to avoid remembering question quirks instead of the actual answer.
- All questions support an optional explanation that you can open after answering
- Typed answers allow small typos, and you decide whether a typo counts as correct (can be turned off per quiz, for answers that must be exact)

### Spaced Repetition (SRS)
Leerlus uses a **spaced repetition system** to surface the right cards at the right time. After answering, you rate how well you knew it (*Again*, *Hard*, *Good*, or *Easy*) and Leerlus schedules your next review accordingly. Similar to Anki, but not limited to flashcards.

- Choose between **FSRS** (the default, also used by Anki) and the classic **SM-2** algorithm
- Limit how many new questions are introduced per day
- Export your review history to optimize FSRS for your own memory

### Other Features
- Sync across devices (local network)
- Favorites
- Folder organization
- Daily Streaks (Study Reminders)
- Statistics
- Local backups
- English and Dutch language support

---

## Platforms

| Platform | Supported |
|----------|-----------|
| Android  | ✅        |
| Windows  | ✅        |

---

## Getting Started

1. Download and install Leerlus for your platform
2. Create a folder and add your first quiz
3. Add questions using any of the supported answer types
4. Start a study session, or import a .lus file to hit the ground running

---

## Import & Export

You can **export** your quizzes and questions to a .lus file for backup or sharing, and **import** them on another device. All your content stays yours.

---

## Map quizzes

**Map** questions ask you to tap a named region on an offline vector map: pinch to zoom, tap to answer, no connection needed. The offline map shows cities, main roads and rivers. Map packs (Indonesian kabupaten, Dutch gemeentes, phone area codes) are built with the Mapquizdata scripts in the separate lus_builder project and imported as .lus files.

- **Borders fade out as you learn.** In spaced repetition a map card starts with the region borders drawn. Once it graduates it starts over without borders, so you learn where the region is rather than its shape; two misses in a row bring the borders back. Outside spaced repetition a button on the map shows or hides them.
- **Online map (optional).** The layers button on the map (or Settings) switches to the OpenStreetMap road map. It needs a connection; tiles you have seen are kept for offline use.
- **The view stays put.** The next question on the same map starts where you left off.

Map data: [geoBoundaries](https://www.geoboundaries.org) (BPS, OCHA), CBS / PDOK gebiedsindelingen, phone area code maps from super-duper.fr (Flamby), landmarks from [Natural Earth](https://www.naturalearthdata.com), place names from Wikidata. Online map: © [OpenStreetMap](https://www.openstreetmap.org/copyright) contributors.

---

## Privacy

Leerlus stores everything **locally on your device**. No account, no data sent to external servers. (The one exception is the optional online map background for map questions, off by default: when you turn it on, map tiles are downloaded from the OpenStreetMap tile server.) Syncing between your own devices happens directly over your local network.
