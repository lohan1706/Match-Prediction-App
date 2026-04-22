
CREATE TABLE IF NOT EXISTS teams (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100) UNIQUE NOT NULL
);

CREATE TABLE IF NOT EXISTS football_matches (
    id SERIAL PRIMARY KEY,
    season INT NOT NULL,
    home_team VARCHAR(100) NOT NULL,
    away_team VARCHAR(100) NOT NULL,
    home_score INT,
    away_score INT,
    result VARCHAR(10),
    date VARCHAR(50)
);

CREATE TABLE IF NOT EXISTS match_stats (
    id SERIAL PRIMARY KEY,
    match_id INT UNIQUE NOT NULL REFERENCES football_matches(id) ON DELETE CASCADE,
    home_goals_avg FLOAT,
    away_goals_avg FLOAT,
    home_win_rate FLOAT,
    away_win_rate FLOAT
);

CREATE TABLE IF NOT EXISTS train_log (
    id SERIAL PRIMARY KEY,
    model_version VARCHAR(50) NOT NULL,
    accuracy FLOAT NOT NULL,
    created_at TIMESTAMP DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_matches_season ON football_matches(season);
CREATE INDEX IF NOT EXISTS idx_matches_date ON football_matches(date);
