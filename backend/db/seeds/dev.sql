BEGIN;

WITH upsert_user AS (
    INSERT INTO users (id, email, display_name)
    VALUES (
        '7c0d4d66-3a45-4f4e-9b32-3b5c3a1f8d7e',
        'dev@biblio.local',
        'Dev User'
    )
    ON CONFLICT (email) DO UPDATE
        SET display_name = EXCLUDED.display_name,
            updated_at = now()
    RETURNING id
)
INSERT INTO libraries (id, name, created_by_user_id)
SELECT
    '9f6a4c2e-8b13-4b7d-a2ce-5f1d93e6b0c4',
    'Dev Library',
    id
FROM upsert_user
ON CONFLICT (id) DO UPDATE
    SET name = EXCLUDED.name,
        created_by_user_id = EXCLUDED.created_by_user_id,
        updated_at = now();

INSERT INTO library_members (library_id, user_id, role)
SELECT
    '9f6a4c2e-8b13-4b7d-a2ce-5f1d93e6b0c4',
    u.id,
    'owner'::library_role
FROM users AS u
WHERE u.email = 'dev@biblio.local'
ON CONFLICT (library_id, user_id) DO UPDATE
    SET role = EXCLUDED.role;

COMMIT;
