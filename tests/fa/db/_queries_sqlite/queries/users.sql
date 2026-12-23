-- name: کاربر_با_نام :one
SELECT * FROM users WHERE name = :نام;

-- name: Older :many
SELECT name, age FROM users WHERE age >= :سن ORDER BY id;
