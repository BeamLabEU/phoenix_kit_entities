defmodule PhoenixKitEntities.MigrationsTest do
  use ExUnit.Case, async: true

  alias PhoenixKitEntities.Migrations

  @tables ~w(phoenix_kit_entities phoenix_kit_entity_data)

  @indexes ~w(
    phoenix_kit_entities_created_by_uuid_idx
    phoenix_kit_entities_name_uidx
    phoenix_kit_entities_status_idx
    phoenix_kit_entities_uuid_idx
    phoenix_kit_entity_data_created_by_uuid_idx
    phoenix_kit_entity_data_entity_position_idx
    phoenix_kit_entity_data_entity_uuid_idx
    phoenix_kit_entity_data_parent_index
    phoenix_kit_entity_data_slug_idx
    phoenix_kit_entity_data_status_idx
    phoenix_kit_entity_data_title_idx
    phoenix_kit_entity_data_uuid_idx
  )

  @constraints ~w(
    phoenix_kit_entities_pkey
    phoenix_kit_entity_data_pkey
    fk_entity_data_entity_uuid
    phoenix_kit_entity_data_parent_uuid_fkey
  )

  test "chain is V3 and marks phoenix_kit_entities" do
    assert Migrations.current_version() == 3
    assert Migrations.version_table() == "phoenix_kit_entities"
  end

  test "up_statements creates every owned table idempotently and stamps the marker" do
    stmts = Migrations.up_statements("public")

    for t <- @tables do
      assert Enum.any?(stmts, &String.contains?(&1, "CREATE TABLE IF NOT EXISTS public.#{t} ("))
    end

    assert List.last(stmts) == "COMMENT ON TABLE public.phoenix_kit_entities IS 'pkn_schema:3'"
  end

  test "V2 creates the field-index functions, immutable and schema-qualified" do
    stmts = Migrations.up_statements("public")

    for name <- ~w(field_text try_numeric try_date idx_numeric idx_date idx_text) do
      stmt =
        Enum.find(
          stmts,
          &(&1 =~ "CREATE OR REPLACE FUNCTION public.phoenix_kit_entities_#{name}(")
        )

      assert stmt, "missing function #{name}"
      assert stmt =~ "IMMUTABLE"

      # PARALLEL SAFE, so no EXCEPTION block: its subtransaction fails in a
      # parallel scan or a parallel index build on Postgres before 17.
      assert stmt =~ "LANGUAGE sql"
      refute stmt =~ "EXCEPTION"
    end

    idx = Enum.find(stmts, &(&1 =~ "FUNCTION public.phoenix_kit_entities_idx_numeric("))

    assert idx =~
             "public.phoenix_kit_entities_try_numeric(public.phoenix_kit_entities_field_text("
  end

  test "no statement can destroy data, in either direction" do
    all = Migrations.up_statements("public") ++ Migrations.down_statements("public", 0)

    for s <- all do
      # `ON DELETE CASCADE|RESTRICT|SET NULL` is core's own FK referential
      # action, copied verbatim from the dump authority — not a DROP/
      # TRUNCATE/DELETE statement. Strip it before scanning for the real
      # destructive verbs the Global Constraints forbid.
      scanned =
        Regex.replace(~r/ON DELETE (CASCADE|RESTRICT|SET NULL|SET DEFAULT|NO ACTION)/i, s, "")

      refute scanned =~ ~r/\b(DROP|TRUNCATE|DELETE)\b/i, "destructive statement: #{s}"
      refute scanned =~ ~r/ALTER TABLE .* DROP/i, "destructive statement: #{s}"
    end
  end

  test "every CREATE INDEX and constraint is guarded" do
    for s <- Migrations.up_statements("public"), s =~ ~r/CREATE (UNIQUE )?INDEX/ do
      assert s =~ ~r/CREATE (UNIQUE )?INDEX IF NOT EXISTS/
    end

    for s <- Migrations.up_statements("public"), s =~ ~r/ADD CONSTRAINT/ do
      assert s =~ ~r/DO \$(?:pk_guard)?\$/ and s =~ ~r/IF NOT EXISTS/
    end
  end

  test "every pinned index and constraint name is present in up_statements" do
    stmts = Migrations.up_statements("public")
    joined = Enum.join(stmts, "\n")

    for name <- @indexes do
      assert joined =~ ~r/CREATE (UNIQUE )?INDEX IF NOT EXISTS #{name}\b/,
             "missing index: #{name}"
    end

    for name <- @constraints do
      assert joined =~ ~r/ADD CONSTRAINT #{name}\b/, "missing constraint: #{name}"
    end
  end

  test "down only rewrites the marker" do
    assert Migrations.down_statements("public", 0) ==
             ["COMMENT ON TABLE public.phoenix_kit_entities IS NULL"]

    assert Migrations.down_statements("public", 1) ==
             ["COMMENT ON TABLE public.phoenix_kit_entities IS 'pkn_schema:1'"]
  end

  test "prefix is validated before it reaches DDL" do
    assert_raise ArgumentError, fn -> Migrations.up_statements("public; DROP") end
  end

  test "the module registers the chain" do
    assert PhoenixKitEntities.migration_module() == Migrations
  end
end
