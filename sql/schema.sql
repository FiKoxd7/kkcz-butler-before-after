CREATE DATABASE IF NOT EXISTS czv_analytics
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_unicode_ci;

USE czv_analytics;

CREATE TABLE IF NOT EXISTS players (
    player_id       VARCHAR(32)  NOT NULL,
    full_name       VARCHAR(100) NOT NULL,
    position        VARCHAR(20)  NULL,
    jersey_number   VARCHAR(5)   NULL,
    is_active       TINYINT(1)   NOT NULL DEFAULT 1,
    PRIMARY KEY (player_id)
);

CREATE TABLE IF NOT EXISTS games (
    game_id         VARCHAR(32)  NOT NULL,   
    competition     ENUM('EL', 'ABA') NOT NULL,
    season          SMALLINT     NOT NULL,
    round_number    TINYINT UNSIGNED NULL,
    game_date       DATE         NOT NULL,
    opponent        VARCHAR(100) NOT NULL,
    is_home         TINYINT(1)   NOT NULL,
    czv_score       SMALLINT UNSIGNED NOT NULL,
    opp_score       SMALLINT UNSIGNED NOT NULL,
    is_win          TINYINT(1)   NOT NULL,
    roster_period   ENUM('pre_exit', 'post_exit') NOT NULL,
    butler_played   TINYINT(1)   NOT NULL,
    PRIMARY KEY (game_id),
    INDEX idx_games_comp_date (competition, game_date),
    INDEX idx_games_period (roster_period)
);

CREATE TABLE IF NOT EXISTS player_game_stats (
    game_id         VARCHAR(32)  NOT NULL,
    player_id       VARCHAR(32)  NOT NULL,
    is_starter      TINYINT(1)   NOT NULL DEFAULT 0,
    minutes_played  DECIMAL(5,2) NOT NULL DEFAULT 0.00,

    fg2_made        TINYINT UNSIGNED NOT NULL DEFAULT 0,
    fg2_attempted   TINYINT UNSIGNED NOT NULL DEFAULT 0,
    fg3_made        TINYINT UNSIGNED NOT NULL DEFAULT 0,
    fg3_attempted   TINYINT UNSIGNED NOT NULL DEFAULT 0,
    ft_made         TINYINT UNSIGNED NOT NULL DEFAULT 0,
    ft_attempted    TINYINT UNSIGNED NOT NULL DEFAULT 0,

    points          TINYINT UNSIGNED NOT NULL DEFAULT 0,
    off_rebounds    TINYINT UNSIGNED NOT NULL DEFAULT 0,
    def_rebounds    TINYINT UNSIGNED NOT NULL DEFAULT 0,
    total_rebounds  TINYINT UNSIGNED NOT NULL DEFAULT 0,
    assists         TINYINT UNSIGNED NOT NULL DEFAULT 0,
    steals          TINYINT UNSIGNED NOT NULL DEFAULT 0,
    turnovers       TINYINT UNSIGNED NOT NULL DEFAULT 0,
    blocks          TINYINT UNSIGNED NOT NULL DEFAULT 0,
    fouls_committed TINYINT UNSIGNED NOT NULL DEFAULT 0,
    fouls_drawn     TINYINT UNSIGNED NOT NULL DEFAULT 0,

    plus_minus      SMALLINT NOT NULL DEFAULT 0,
    pir             SMALLINT NOT NULL DEFAULT 0,

    PRIMARY KEY (game_id, player_id),
    CONSTRAINT fk_stats_game
        FOREIGN KEY (game_id) REFERENCES games(game_id),
    CONSTRAINT fk_stats_player
        FOREIGN KEY (player_id) REFERENCES players(player_id)
);

UPDATE players SET is_active = 0 WHERE player_id = '014163';

select * from games
select * from player_game_stats
select * from players

SELECT butler_played, COUNT(*) AS games_count
FROM games
GROUP BY butler_played;

SELECT g.game_id, g.opponent, g.czv_score, SUM(s.points) AS sum_player_pts
FROM games g
JOIN player_game_stats s ON g.game_id = s.game_id
GROUP BY g.game_id, g.opponent, g.czv_score
HAVING g.czv_score <> SUM(s.points);