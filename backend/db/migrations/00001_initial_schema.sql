-- +goose Up
CREATE EXTENSION IF NOT EXISTS citext;
CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE TYPE media_type AS ENUM (
    'book',
    'ebook',
    'audiobook',
    'movie',
    'tv_series',
    'music',
    'game',
    'other'
);

CREATE TYPE catalog_scope AS ENUM (
    'global',
    'private'
);

CREATE TYPE library_role AS ENUM (
    'owner',
    'admin',
    'member',
    'viewer'
);

CREATE TYPE collection_status AS ENUM (
    'in_library',
    'wishlist',
    'archived'
);

CREATE TYPE progress_status AS ENUM (
    'not_started',
    'in_progress',
    'completed',
    'abandoned'
);

CREATE TYPE item_format AS ENUM (
    'hardcover',
    'paperback',
    'ebook',
    'audiobook',
    'dvd',
    'blu_ray',
    'digital',
    'other'
);

CREATE TYPE item_condition AS ENUM (
    'new',
    'good',
    'worn',
    'damaged',
    'unknown'
);

-- +goose StatementBegin
CREATE FUNCTION set_updated_at()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    NEW.updated_at = now();
    RETURN NEW;
END;
$$;
-- +goose StatementEnd

CREATE TABLE users (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    email citext NOT NULL UNIQUE,
    display_name text,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE libraries (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    name text NOT NULL CHECK (btrim(name) <> ''),
    created_by_user_id uuid REFERENCES users(id) ON DELETE SET NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE library_members (
    library_id uuid NOT NULL REFERENCES libraries(id) ON DELETE CASCADE,
    user_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    role library_role NOT NULL DEFAULT 'member',
    created_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (library_id, user_id)
);

CREATE TABLE catalog_items (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    media_type media_type NOT NULL,
    scope catalog_scope NOT NULL DEFAULT 'global',
    source_catalog_item_id uuid REFERENCES catalog_items(id) ON DELETE SET NULL,
    title text NOT NULL CHECK (btrim(title) <> ''),
    subtitle text,
    description text,
    publisher text,
    published_date date,
    language_code text,
    cover_url text,
    metadata jsonb NOT NULL DEFAULT '{}'::jsonb CHECK (jsonb_typeof(metadata) = 'object'),
    created_by_user_id uuid REFERENCES users(id) ON DELETE SET NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE catalog_identifiers (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    catalog_item_id uuid NOT NULL REFERENCES catalog_items(id) ON DELETE CASCADE,
    scheme text NOT NULL CHECK (btrim(scheme) <> ''),
    value text NOT NULL CHECK (btrim(value) <> ''),
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (catalog_item_id, scheme, value)
);

CREATE TABLE contributors (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    name text NOT NULL CHECK (btrim(name) <> ''),
    sort_name text,
    metadata jsonb NOT NULL DEFAULT '{}'::jsonb CHECK (jsonb_typeof(metadata) = 'object'),
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE contributor_identifiers (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    contributor_id uuid NOT NULL REFERENCES contributors(id) ON DELETE CASCADE,
    scheme text NOT NULL CHECK (btrim(scheme) <> ''),
    value text NOT NULL CHECK (btrim(value) <> ''),
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (contributor_id, scheme, value)
);

CREATE TABLE catalog_item_contributors (
    catalog_item_id uuid NOT NULL REFERENCES catalog_items(id) ON DELETE CASCADE,
    contributor_id uuid NOT NULL REFERENCES contributors(id) ON DELETE RESTRICT,
    role text NOT NULL CHECK (btrim(role) <> ''),
    position integer NOT NULL CHECK (position > 0),
    PRIMARY KEY (catalog_item_id, contributor_id, role),
    UNIQUE (catalog_item_id, role, position)
);

CREATE TABLE series (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    scope catalog_scope NOT NULL DEFAULT 'global',
    name text NOT NULL CHECK (btrim(name) <> ''),
    sort_name text,
    description text,
    metadata jsonb NOT NULL DEFAULT '{}'::jsonb CHECK (jsonb_typeof(metadata) = 'object'),
    created_by_user_id uuid REFERENCES users(id) ON DELETE SET NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE catalog_item_series (
    catalog_item_id uuid NOT NULL REFERENCES catalog_items(id) ON DELETE CASCADE,
    series_id uuid NOT NULL REFERENCES series(id) ON DELETE CASCADE,
    position numeric(8, 2) CHECK (position IS NULL OR position > 0),
    position_label text,
    PRIMARY KEY (catalog_item_id, series_id)
);

CREATE TABLE library_items (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    library_id uuid NOT NULL REFERENCES libraries(id) ON DELETE CASCADE,
    catalog_item_id uuid NOT NULL REFERENCES catalog_items(id) ON DELETE RESTRICT,
    collection_status collection_status NOT NULL DEFAULT 'in_library',
    progress_status progress_status NOT NULL DEFAULT 'not_started',
    rating smallint CHECK (rating IS NULL OR rating BETWEEN 1 AND 5),
    notes text,
    created_by_user_id uuid REFERENCES users(id) ON DELETE SET NULL,
    updated_by_user_id uuid REFERENCES users(id) ON DELETE SET NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (library_id, catalog_item_id)
);

CREATE TABLE library_item_copies (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    library_item_id uuid NOT NULL REFERENCES library_items(id) ON DELETE CASCADE,
    format item_format,
    condition item_condition,
    location text,
    copy_label text,
    acquired_at date,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE loans (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    library_item_copy_id uuid NOT NULL REFERENCES library_item_copies(id) ON DELETE CASCADE,
    borrower_user_id uuid REFERENCES users(id) ON DELETE SET NULL,
    borrower_name text,
    borrower_contact text,
    loaned_at timestamptz NOT NULL DEFAULT now(),
    due_at timestamptz,
    returned_at timestamptz,
    notes text,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    CHECK (borrower_user_id IS NOT NULL OR nullif(btrim(borrower_name), '') IS NOT NULL),
    CHECK (due_at IS NULL OR due_at >= loaned_at),
    CHECK (returned_at IS NULL OR returned_at >= loaned_at)
);

CREATE TABLE library_item_overrides (
    library_item_id uuid PRIMARY KEY REFERENCES library_items(id) ON DELETE CASCADE,
    title text,
    subtitle text,
    description text,
    publisher text,
    published_date date,
    language_code text,
    cover_url text,
    updated_by_user_id uuid REFERENCES users(id) ON DELETE SET NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE tags (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    library_id uuid NOT NULL REFERENCES libraries(id) ON DELETE CASCADE,
    name text NOT NULL CHECK (btrim(name) <> ''),
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE library_item_tags (
    library_item_id uuid NOT NULL REFERENCES library_items(id) ON DELETE CASCADE,
    tag_id uuid NOT NULL REFERENCES tags(id) ON DELETE CASCADE,
    PRIMARY KEY (library_item_id, tag_id)
);

CREATE INDEX library_members_user_id_idx ON library_members(user_id);

CREATE INDEX catalog_items_scope_media_type_idx ON catalog_items(scope, media_type);
CREATE INDEX catalog_items_source_catalog_item_id_idx ON catalog_items(source_catalog_item_id);
CREATE INDEX catalog_items_title_idx ON catalog_items(title);
CREATE INDEX catalog_items_created_by_user_id_idx ON catalog_items(created_by_user_id);

CREATE INDEX catalog_identifiers_scheme_value_idx ON catalog_identifiers(scheme, value);
CREATE INDEX catalog_identifiers_catalog_item_id_idx ON catalog_identifiers(catalog_item_id);

CREATE INDEX contributors_name_idx ON contributors(name);
CREATE INDEX contributors_sort_name_idx ON contributors(sort_name);

CREATE INDEX contributor_identifiers_scheme_value_idx ON contributor_identifiers(scheme, value);
CREATE INDEX contributor_identifiers_contributor_id_idx ON contributor_identifiers(contributor_id);

CREATE INDEX catalog_item_contributors_contributor_id_idx ON catalog_item_contributors(contributor_id);
CREATE INDEX catalog_item_contributors_catalog_item_role_idx ON catalog_item_contributors(catalog_item_id, role);

CREATE INDEX series_scope_idx ON series(scope);
CREATE INDEX series_name_idx ON series(name);
CREATE INDEX series_sort_name_idx ON series(sort_name);
CREATE INDEX series_created_by_user_id_idx ON series(created_by_user_id);

CREATE INDEX catalog_item_series_series_id_idx ON catalog_item_series(series_id);

CREATE INDEX library_items_catalog_item_id_idx ON library_items(catalog_item_id);
CREATE INDEX library_items_collection_status_idx ON library_items(collection_status);
CREATE INDEX library_items_progress_status_idx ON library_items(progress_status);
CREATE INDEX library_items_created_by_user_id_idx ON library_items(created_by_user_id);

CREATE INDEX library_item_copies_library_item_id_idx ON library_item_copies(library_item_id);

CREATE INDEX loans_library_item_copy_id_idx ON loans(library_item_copy_id);
CREATE INDEX loans_borrower_user_id_idx ON loans(borrower_user_id);
CREATE UNIQUE INDEX loans_one_active_per_copy_idx ON loans(library_item_copy_id)
    WHERE returned_at IS NULL;

CREATE UNIQUE INDEX tags_library_name_unique_idx ON tags(library_id, lower(btrim(name)));

CREATE INDEX library_item_tags_tag_id_idx ON library_item_tags(tag_id);

CREATE TRIGGER users_set_updated_at
    BEFORE UPDATE ON users
    FOR EACH ROW
    EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER libraries_set_updated_at
    BEFORE UPDATE ON libraries
    FOR EACH ROW
    EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER catalog_items_set_updated_at
    BEFORE UPDATE ON catalog_items
    FOR EACH ROW
    EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER contributors_set_updated_at
    BEFORE UPDATE ON contributors
    FOR EACH ROW
    EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER series_set_updated_at
    BEFORE UPDATE ON series
    FOR EACH ROW
    EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER library_items_set_updated_at
    BEFORE UPDATE ON library_items
    FOR EACH ROW
    EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER library_item_copies_set_updated_at
    BEFORE UPDATE ON library_item_copies
    FOR EACH ROW
    EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER loans_set_updated_at
    BEFORE UPDATE ON loans
    FOR EACH ROW
    EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER library_item_overrides_set_updated_at
    BEFORE UPDATE ON library_item_overrides
    FOR EACH ROW
    EXECUTE FUNCTION set_updated_at();

-- +goose Down
DROP TABLE IF EXISTS library_item_tags;
DROP TABLE IF EXISTS tags;
DROP TABLE IF EXISTS library_item_overrides;
DROP TABLE IF EXISTS loans;
DROP TABLE IF EXISTS library_item_copies;
DROP TABLE IF EXISTS library_items;
DROP TABLE IF EXISTS catalog_item_series;
DROP TABLE IF EXISTS series;
DROP TABLE IF EXISTS catalog_item_contributors;
DROP TABLE IF EXISTS contributor_identifiers;
DROP TABLE IF EXISTS contributors;
DROP TABLE IF EXISTS catalog_identifiers;
DROP TABLE IF EXISTS catalog_items;
DROP TABLE IF EXISTS library_members;
DROP TABLE IF EXISTS libraries;
DROP TABLE IF EXISTS users;

DROP FUNCTION IF EXISTS set_updated_at();

DROP TYPE IF EXISTS item_condition;
DROP TYPE IF EXISTS item_format;
DROP TYPE IF EXISTS progress_status;
DROP TYPE IF EXISTS collection_status;
DROP TYPE IF EXISTS library_role;
DROP TYPE IF EXISTS catalog_scope;
DROP TYPE IF EXISTS media_type;
