USE czv_analytics;

-- 1. Zvezda sa i bez Butlera
CREATE OR REPLACE VIEW vw_team_split AS
SELECT
    competition,
    butler_played,
    CASE WHEN butler_played = 1 THEN 'With Butler' ELSE 'Without Butler' END AS split_label,
    COUNT(*) AS games_played,
    SUM(is_win) AS wins,
    COUNT(*) - SUM(is_win) AS losses,
    ROUND(100.0 * SUM(is_win) / NULLIF(COUNT(*), 0), 1) AS win_pct,
    ROUND(AVG(czv_score), 1) AS avg_pts_for,
    ROUND(AVG(opp_score), 1) AS avg_pts_against,
    ROUND(AVG(CAST(czv_score AS SIGNED) - CAST(opp_score AS SIGNED)), 1) AS avg_point_diff
FROM games
GROUP BY competition, butler_played;

-- 2. Statistike igraca razdvojene na to da li je Butler igrao ili ne
CREATE OR REPLACE VIEW vw_player_split_stats AS
SELECT
    g.competition,
    p.player_id,
    p.full_name,
    p.position,
    p.is_active,
    g.butler_played,
    CASE WHEN g.butler_played = 1 THEN 'With Butler' ELSE 'Without Butler' END AS split_label,
    COUNT(*) AS games_played,

    -- Proseci po utakmici
    ROUND(AVG(s.minutes_played), 1) AS avg_min,
    ROUND(AVG(s.points), 1) AS avg_pts,
    ROUND(AVG(s.assists), 1) AS avg_ast,
    ROUND(AVG(s.total_rebounds), 1) AS avg_reb,
    ROUND(AVG(s.turnovers), 1) AS avg_to,
    ROUND(AVG(s.plus_minus), 1) AS avg_plus_minus,
    ROUND(AVG(s.pir), 1) AS avg_pir,

    -- Normalizovano na 40 minuta 
    ROUND(40.0 * SUM(s.points) / NULLIF(SUM(s.minutes_played), 0), 1) AS pts_per_40,
    ROUND(40.0 * SUM(s.assists) / NULLIF(SUM(s.minutes_played), 0), 1) AS ast_per_40,
    ROUND(40.0 * SUM(s.total_rebounds) / NULLIF(SUM(s.minutes_played), 0), 1) AS reb_per_40,
    ROUND(40.0 * SUM(s.pir) / NULLIF(SUM(s.minutes_played), 0), 1) AS pir_per_40,

    -- Efikasnost 
    ROUND(100.0 * SUM(s.fg2_made) / NULLIF(SUM(s.fg2_attempted), 0), 1) AS fg2_pct,
    ROUND(100.0 * SUM(s.fg3_made) / NULLIF(SUM(s.fg3_attempted), 0), 1) AS fg3_pct,
    ROUND(100.0 * SUM(s.ft_made) / NULLIF(SUM(s.ft_attempted), 0), 1) AS ft_pct,
    ROUND(
        100.0 * SUM(s.points) /
        NULLIF(2.0 * (SUM(s.fg2_attempted) + SUM(s.fg3_attempted) + 0.44 * SUM(s.ft_attempted)), 0),
        1
    ) AS ts_pct,
    ROUND(SUM(s.assists) / NULLIF(SUM(s.turnovers), 0), 2) AS ast_to_ratio

FROM player_game_stats s
JOIN games g ON s.game_id = g.game_id
JOIN players p ON s.player_id = p.player_id
GROUP BY g.competition, p.player_id, p.full_name, p.position, p.is_active, g.butler_played;


-- 3. Direktno poređenje "pre i posle" po igraču
CREATE OR REPLACE VIEW vw_player_impact_delta AS
SELECT
    competition,
    player_id,
    full_name,
    position,
    COALESCE(MAX(CASE WHEN butler_played = 1 THEN games_played END), 0) AS games_with,
    COALESCE(MAX(CASE WHEN butler_played = 0 THEN games_played END), 0) AS games_without,

    MAX(CASE WHEN butler_played = 1 THEN avg_min END) AS min_with,
    MAX(CASE WHEN butler_played = 0 THEN avg_min END) AS min_without,
    ROUND(
        MAX(CASE WHEN butler_played = 0 THEN avg_min END) -
        MAX(CASE WHEN butler_played = 1 THEN avg_min END),
        1
    ) AS delta_min,

    MAX(CASE WHEN butler_played = 1 THEN avg_pts END) AS pts_with,
    MAX(CASE WHEN butler_played = 0 THEN avg_pts END) AS pts_without,
    ROUND(
        MAX(CASE WHEN butler_played = 0 THEN avg_pts END) -
        MAX(CASE WHEN butler_played = 1 THEN avg_pts END),
        1
    ) AS delta_pts,

    MAX(CASE WHEN butler_played = 1 THEN avg_ast END) AS ast_with,
    MAX(CASE WHEN butler_played = 0 THEN avg_ast END) AS ast_without,
    ROUND(
        MAX(CASE WHEN butler_played = 0 THEN avg_ast END) -
        MAX(CASE WHEN butler_played = 1 THEN avg_ast END),
        1
    ) AS delta_ast,

    MAX(CASE WHEN butler_played = 1 THEN avg_pir END) AS pir_with,
    MAX(CASE WHEN butler_played = 0 THEN avg_pir END) AS pir_without,
    ROUND(
        MAX(CASE WHEN butler_played = 0 THEN avg_pir END) -
        MAX(CASE WHEN butler_played = 1 THEN avg_pir END),
        1
    ) AS delta_pir,

    MAX(CASE WHEN butler_played = 1 THEN ts_pct END) AS ts_with,
    MAX(CASE WHEN butler_played = 0 THEN ts_pct END) AS ts_without,
    ROUND(
        MAX(CASE WHEN butler_played = 0 THEN ts_pct END) -
        MAX(CASE WHEN butler_played = 1 THEN ts_pct END),
        1
    ) AS delta_ts_pct,

    ROUND(
        MAX(CASE WHEN butler_played = 0 THEN pts_per_40 END) -
        MAX(CASE WHEN butler_played = 1 THEN pts_per_40 END),
        1
    ) AS delta_pts_per_40

FROM vw_player_split_stats
WHERE player_id <> '014163' 
GROUP BY competition, player_id, full_name, position;

SELECT * FROM vw_team_split;

SELECT full_name, games_with, games_without, delta_min, delta_pts, delta_pir, delta_ts_pct
FROM vw_player_impact_delta
WHERE games_with >= 3 AND games_without >= 2
ORDER BY delta_pir DESC;