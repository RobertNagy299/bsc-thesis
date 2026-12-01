-- import-1mil.sql

DROP TABLE IF EXISTS users;

CREATE TABLE users (
    id INTEGER PRIMARY KEY,
    username TEXT,
    email TEXT,
    age INTEGER,
    is_active INTEGER,
    country TEXT
);

\copy users FROM 'users-1mil.csv' WITH (FORMAT csv);
