-- name: AllItems :many
SELECT
    id,
    title
FROM items
ORDER BY id;
