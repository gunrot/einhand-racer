# The leaderboard

A small service for the shared leaderboard: a Cloudflare Worker (`src/index.js`) with a D1 database (`tabelle.sql`).
The game talks to it in `web3d/js/liste.js`. As long as `DIENST` is empty there, the game shows no leaderboard and
sends no requests.

## How it works

- One board per route, mode and difficulty. Each player counts once per board and car, with the best run. 100 entries are kept, 10 are shown.
- At the start of a run the game fetches a signed start mark. Submitting needs that mark, and the claimed driving time
  must fit the time that has really passed. Points have an upper limit that depends on the driving time and difficulty. Endless counts metres (mode `weit`).
  Hunt counts takedowns, then points: mode `fang` stores takedowns × 1,000,000 + points.
  The modes `endlos` and `jagd` only hold old entries that count points, the game no longer sends them.
- Only the pages in `ERLAUBT` may submit. Requests are limited per connection, names are checked for length and bad words.
- None of this makes cheating impossible, the game runs in the player's browser. Delete obvious fakes by hand, see below.
- Runs with changed traffic or a more relaxed gate time do not count.

## Stored data

Nickname, points, driving time, car, date, game version, a random run number and the checksum of a random key. The key
stays in the player's browser and is needed to delete the entries ("Meine Einträge löschen"). The service does not store
IP addresses and has logging switched off. Cloudflare sees them while handling a request.

## Try it locally

Needs Node.js. In this folder:

    npx wrangler d1 execute einhand-racer --local --file tabelle.sql
    npx wrangler dev --var GEHEIM:nur-zum-testen-lokal --var ERLAUBT:http://127.0.0.1:8123

In a second terminal `node test.mjs` checks the service. For the game, serve `web3d` on port 8123
(`python -m http.server 8123 --bind 127.0.0.1`) and open `http://127.0.0.1:8123/?liste=http://127.0.0.1:8787`.
The `liste` parameter only works on localhost.

## Put it online

1. Create a Cloudflare account, then `npx wrangler login`.
2. `npx wrangler d1 create einhand-racer --jurisdiction eu` creates the database in the EU. Copy its number to `database_id` in `wrangler.jsonc`.
3. `npx wrangler d1 execute einhand-racer --remote --file tabelle.sql`
4. `npx wrangler deploy` prints the address of the service.
5. `npx wrangler secret put GEHEIM` asks for a secret: a long random text, at least 16 characters. Never put it in the repository.
6. Enter the address as `DIENST` in `web3d/js/liste.js`, without a slash at the end.

The free plan allows 100,000 requests a day, and the database 5 million rows read and 100,000 written a day (as of
December 2026). Beyond that the service returns errors until midnight UTC, the game keeps working without the leaderboard.

## Update the service

Save a copy of the database first (the folder is not part of the repository), deploy, then count the entries again.
Upload the service before a game version that adds a route, mode or car, otherwise it rejects their entries.

    mkdir -p sicherung
    npx wrangler d1 export einhand-racer --remote --output sicherung/before.sql
    npx wrangler deploy
    npx wrangler d1 execute einhand-racer --remote --command "SELECT count(*), sum(punkte) FROM eintrag"

## Look after it

    npx wrangler d1 execute einhand-racer --remote --command "SELECT nr, brett, name, punkte, zeit, tag FROM eintrag ORDER BY nr DESC LIMIT 20"
    npx wrangler d1 execute einhand-racer --remote --command "DELETE FROM eintrag WHERE nr = 123"
