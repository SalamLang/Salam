-- name: DataOf :one
SELECT data FROM files WHERE id = :id;
