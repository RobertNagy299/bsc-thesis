-- import-10k.sql

DROP TABLE IF EXISTS users;

CREATE TABLE users (
    id INTEGER PRIMARY KEY,
    username TEXT,
    email TEXT,
    age INTEGER,
    is_active INTEGER,
    country TEXT
);

.mode csv
.import users-1mil.csv users
