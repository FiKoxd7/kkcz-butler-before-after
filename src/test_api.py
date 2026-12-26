import requests
import json

SEASON = "E2026"
GAMES_URL = f"https://api-live.euroleague.net/v2/competitions/E/seasons/{SEASON}/games"

response = requests.get(GAMES_URL, timeout=15)
print("Status code (games):", response.status_code)

data = response.json()
all_games = data.get("data", [])
print("Ukupno utakmica u sezoni:", len(all_games))

czv_games = []
for game in all_games:
    local_name = (game.get("local") or {}).get("club", {}).get("name", "")
    road_name = (game.get("road") or {}).get("club", {}).get("name", "")
    played = game.get("played", False)

    if played and ("ZVEZDA" in local_name.upper() or "ZVEZDA" in road_name.upper()):
        czv_games.append(game)

print("Odigranih Zvezdinih utakmica:", len(czv_games))

if czv_games:
    first_game = czv_games[0]
    print("\n--- PRIMER UTAKMICE (games endpoint) ---")
    print(json.dumps(first_game, indent=2, ensure_ascii=False))

    game_code = first_game.get("gameCode")
    stats_url = f"https://api-live.euroleague.net/v2/competitions/E/seasons/{SEASON}/games/{game_code}/stats"
    stats_resp = requests.get(stats_url, timeout=15)
    print("\nStatus code (stats):", stats_resp.status_code)

    if stats_resp.status_code == 200:
        stats_data = stats_resp.json()
        first_player = stats_data["local"]["players"][0]
        print("\n--- PRIMER IGRAČA (stats endpoint) ---")
        print(json.dumps(first_player, indent=2, ensure_ascii=False))

old_game = czv_games[-1]
old_code = old_game["gameCode"]
old_stats = requests.get(
    f"https://api-live.euroleague.net/v2/competitions/E/seasons/{SEASON}/games/{old_code}/stats",
    timeout=15
).json()

czv_side = "local" if old_game["local"]["club"]["code"] == "RED" else "road"
for p in old_stats[czv_side]["players"]:
    name = p["player"]["person"]["name"]
    code = p["player"]["person"]["code"]
    time_played = p["stats"]["timePlayed"]
    pts = p["stats"]["points"]
    if time_played > 0:
        print(f"{code} | {name} | timePlayed={time_played} | pts={pts}")