INIT

DROP TABLE users;

CREATE UNTYPED TABLE users (
    id PRIMARY KEY,
    username,
    email,
    age,
    is_active,
    signup_timestamp
);

IMPORT users FROM 'users-100k.csv';
