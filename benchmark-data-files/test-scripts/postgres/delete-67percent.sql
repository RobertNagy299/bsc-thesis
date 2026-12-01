-- delete-not-gmail.sql
DELETE FROM users WHERE email NOT LIKE '%gmail%';
