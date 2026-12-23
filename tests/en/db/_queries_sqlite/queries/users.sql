-- name: UserByEmail :one
SELECT * FROM users WHERE email = :email;

-- name: Adults :many
-- the adults, oldest first
SELECT id, email, age FROM users
-- a comment in the middle
WHERE age >= :min_age ORDER BY age DESC LIMIT :max_rows;

-- name: Search :many
SELECT * FROM users WHERE email LIKE '%' || :part || '%' OR (:part IS NULL) ORDER BY id;

-- name: Among :many
SELECT * FROM users WHERE age IN (:first, :second) ORDER BY id;

-- name: Span :many
SELECT * FROM users WHERE id BETWEEN :low AND :high ORDER BY id;

-- name: SetBio :execrows
UPDATE users SET bio = :bio, state = :state WHERE id = :id;

-- name: Drop :exec
DELETE FROM users WHERE id = :id;

-- name: Count :one
SELECT COUNT(*) AS n FROM users;

-- name: Swapped :one
SELECT email AS bio, bio AS email, id, age, state FROM users WHERE id = :id;

-- name: Titles :many
SELECT users.email, posts.title FROM users LEFT JOIN posts ON posts.user_id = users.id ORDER BY users.id, posts.id;

-- name: Pairs :many
SELECT * FROM users a, users b WHERE a.id < b.id ORDER BY a.id, b.id;

-- name: Named :many
WITH users AS (SELECT title FROM posts) SELECT * FROM users ORDER BY title;

-- name: Either :many
SELECT * FROM users WHERE age = :age OR age = :age_ ORDER BY id;

-- name: Noted :one
/* a block comment with a ? in it */
SELECT 'one
-- still text' AS note, id FROM users WHERE id = :print;
