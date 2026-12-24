-- name: ByData :one
SELECT * FROM files WHERE data = :data;

-- name: Thumbs :many
SELECT id, thumb, length(data) AS size FROM files ORDER BY id;

-- name: SetThumb :execrows
UPDATE files SET thumb = :thumb WHERE id = :id;

-- name: Hex :one
SELECT id, hex(data) AS digits FROM files WHERE id = :id;
