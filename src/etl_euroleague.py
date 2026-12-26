import os
import time
import requests
import pymysql
from dotenv import load_dotenv

load_dotenv()

SEASON_CODE = "E2026"
CZV_CLUB_CODE = "RED"
BUTLER_PLAYER_ID = "014163"
BASE_URL = f"https://api-live.euroleague.net/v2/competitions/E/seasons/{SEASON_CODE}"


def get_db_connection():
    return pymysql.connect(
        host=os.getenv("DB_HOST", "localhost"),
        port=int(os.getenv("DB_PORT", 3306)),
        user=os.getenv("DB_USER"),
        password=os.getenv("DB_PASSWORD"),
        database=os.getenv("DB_NAME", "czv_analytics"),
        charset="utf8mb4",
    )


def get_existing_game_ids(cursor):
    cursor.execute("SELECT game_id FROM games WHERE competition = 'EL'")
    return {row[0] for row in cursor.fetchall()}


def fetch_czv_played_games():
    resp = requests.get(f"{BASE_URL}/games", timeout=15)
    resp.raise_for_status()
    all_games = resp.json().get("data", [])

    czv_games = []
    for g in all_games:
        local_code = (g.get("local") or {}).get("club", {}).get("code")
        road_code = (g.get("road") or {}).get("club", {}).get("code")
        if g.get("played") and CZV_CLUB_CODE in (local_code, road_code):
            czv_games.append(g)

    czv_games.sort(key=lambda x: x.get("localDate", ""))
    return czv_games


def fetch_game_stats(game_code):
    resp = requests.get(f"{BASE_URL}/games/{game_code}/stats", timeout=15)
    resp.raise_for_status()
    return resp.json()


def run_etl():
    conn = get_db_connection()
    cursor = conn.cursor()

    existing_games = get_existing_game_ids(cursor)
    print(f"Utakmica već u bazi: {len(existing_games)}")

    games = fetch_czv_played_games()
    new_games = [g for g in games if g["identifier"] not in existing_games]
    print(f"Novih odigranih Zvezdinih utakmica za upis: {len(new_games)}\n")

    for g in new_games:
        game_id = g["identifier"]
        game_code = g["gameCode"]
        is_home = 1 if g["local"]["club"]["code"] == CZV_CLUB_CODE else 0

        czv_info = g["local"] if is_home else g["road"]
        opp_info = g["road"] if is_home else g["local"]

        czv_score = int(czv_info["score"])
        opp_score = int(opp_info["score"])
        is_win = 1 if czv_score > opp_score else 0
        opponent = opp_info["club"].get("abbreviatedName") or opp_info["club"]["name"]
        game_date = g["localDate"][:10]
        round_number = g.get("round")
        season_year = int(g["season"]["year"])

        stats_json = fetch_game_stats(game_code)
        czv_side = "local" if is_home else "road"
        raw_players = stats_json[czv_side]["players"]

        played_players = [
            p for p in raw_players
            if float((p.get("stats") or {}).get("timePlayed") or 0) > 0
        ]

        butler_played = 1 if any(
            str(p["player"]["person"]["code"]).strip() == BUTLER_PLAYER_ID
            for p in played_players
        ) else 0

        cursor.execute(
            """
            INSERT INTO games (
                game_id, competition, season, round_number, game_date,
                opponent, is_home, czv_score, opp_score, is_win, butler_played
            )
            VALUES (%s, 'EL', %s, %s, %s, %s, %s, %s, %s, %s, %s)
            """,
            (
                game_id, season_year, round_number, game_date,
                opponent, is_home, czv_score, opp_score, is_win, butler_played,
            ),
        )

        for p in played_players:
            person = p["player"]["person"]
            player_id = str(person["code"]).strip()
            full_name = person["name"].strip()
            position = p["player"].get("positionName")
            jersey_number = str(p["player"].get("dorsal") or "").strip() or None
            s = p["stats"]

            cursor.execute(
                """
                INSERT INTO players (player_id, full_name, position, jersey_number, is_active)
                VALUES (%s, %s, %s, %s, 1)
                ON DUPLICATE KEY UPDATE
                    full_name = VALUES(full_name),
                    position = VALUES(position),
                    jersey_number = VALUES(jersey_number)
                """,
                (player_id, full_name, position, jersey_number),
            )

            cursor.execute(
                """
                INSERT INTO player_game_stats (
                    game_id, player_id, is_starter, minutes_played,
                    fg2_made, fg2_attempted, fg3_made, fg3_attempted,
                    ft_made, ft_attempted, points,
                    off_rebounds, def_rebounds, total_rebounds,
                    assists, steals, turnovers, blocks,
                    fouls_committed, fouls_drawn, plus_minus, pir
                )
                VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s)
                ON DUPLICATE KEY UPDATE
                    minutes_played = VALUES(minutes_played),
                    points = VALUES(points),
                    pir = VALUES(pir)
                """,
                (
                    game_id,
                    player_id,
                    1 if s.get("startFive") else 0,
                    round(float(s.get("timePlayed") or 0) / 60.0, 2),
                    int(s.get("fieldGoalsMade2") or 0),
                    int(s.get("fieldGoalsAttempted2") or 0),
                    int(s.get("fieldGoalsMade3") or 0),
                    int(s.get("fieldGoalsAttempted3") or 0),
                    int(s.get("freeThrowsMade") or 0),
                    int(s.get("freeThrowsAttempted") or 0),
                    int(s.get("points") or 0),
                    int(s.get("offensiveRebounds") or 0),
                    int(s.get("defensiveRebounds") or 0),
                    int(s.get("totalRebounds") or 0),
                    int(s.get("assistances") or 0),
                    int(s.get("steals") or 0),
                    int(s.get("turnovers") or 0),
                    int(s.get("blocksFavour") or 0),
                    int(s.get("foulsCommited") or 0),
                    int(s.get("foulsReceived") or 0),
                    int(s.get("plusMinus") or 0),
                    int(s.get("valuation") or 0),
                ),
            )

        conn.commit()
        print(
            f"[OK] {game_id} | {game_date} | vs {opponent} | "
            f"{czv_score}-{opp_score} | Butler: {butler_played} | igrača: {len(played_players)}"
        )
        time.sleep(0.2)

    cursor.close()
    conn.close()
    print("\nGotovo!")


if __name__ == "__main__":
    run_etl()