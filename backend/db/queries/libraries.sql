-- name: ListLibrariesForUser :many
SELECT
    l.id,
    l.name,
    l.created_by_user_id,
    l.created_at,
    l.updated_at,
    lm.role
FROM libraries AS l
JOIN library_members AS lm
    ON lm.library_id = l.id
WHERE lm.user_id = $1
ORDER BY l.created_at ASC;
