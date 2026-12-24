-- name: After :many
SELECT * FROM events WHERE starts > :since ORDER BY starts;
