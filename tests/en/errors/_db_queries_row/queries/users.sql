-- name: Adults :many
SELECT * FROM users WHERE age >= :min_age;
