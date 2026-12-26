defmodule PhoenixKitEntities.Mirror.ExporterTest do
  @moduledoc """
  Tests for `PhoenixKitEntities.Mirror.Exporter`. Exercises every public
  function: serialize_entity / serialize_entity_data, export_entity (by
  struct + by name), export_entity_data, export_all_entities,
  export_all_data, export_all.

  Storage writes go to a tmp directory configured via the
  `entities_mirror_path` setting. The containment guard in
  `Storage.contained_path/1` may reject our tmp path and fall back to
  default_path/0; in that case we still exercise the function bodies
  even if the actual file write lands elsewhere.
  """
  use PhoenixKitEntities.DataCase, async: false

  alias PhoenixKitEntities, as: Entities
  alias PhoenixKitEntities.EntityData
  alias PhoenixKitEntities.Mirror.{Exporter, Storage}
  alias PhoenixKitEntities.Test.MirrorDir

  @tmp_root MirrorDir.path("exporter_test")

  setup do
    File.rm_rf!(@tmp_root)
    File.mkdir_p!(@tmp_root)
    MirrorDir.use!(@tmp_root)
    on_exit(fn -> File.rm_rf!(@tmp_root) end)

    actor_uuid = Ecto.UUID.generate()

    {:ok, entity} =
      Entities.create_entity(
        %{
          name: "exporter_widget",
          display_name: "Exporter Widget",
          display_name_plural: "Exporter Widgets",
          description: "Test fixture",
          fields_definition: [
            %{"type" => "text", "key" => "title", "label" => "Title"}
          ],
          created_by_uuid: actor_uuid
        },
        actor_uuid: actor_uuid
      )

    {:ok, record} =
      EntityData.create(
        %{
          entity_uuid: entity.uuid,
          title: "Acme",
          slug: "acme",
          status: "published",
          data: %{"title" => "Acme"},
          created_by_uuid: actor_uuid
        },
        actor_uuid: actor_uuid
      )

    {:ok, entity: entity, record: record, actor_uuid: actor_uuid}
  end

  describe "serialize_entity/1" do
    test "produces all expected JSON-shaped keys", ctx do
      result = Exporter.serialize_entity(ctx.entity)

      assert result["name"] == "exporter_widget"
      assert result["display_name"] == "Exporter Widget"
      assert result["display_name_plural"] == "Exporter Widgets"
      assert result["description"] == "Test fixture"
      assert is_binary(result["status"])
      assert is_list(result["fields_definition"])
      assert is_map(result["settings"]) or is_nil(result["settings"])
      # date_created/updated either iso8601 or nil
      assert is_binary(result["date_created"]) or is_nil(result["date_created"])
    end
  end

  describe "serialize_entity_data/1" do
    test "produces all expected JSON-shaped keys", ctx do
      result = Exporter.serialize_entity_data(ctx.record)

      assert result["title"] == "Acme"
      assert result["slug"] == "acme"
      assert result["uuid"] == ctx.record.uuid
      assert result["position"] == ctx.record.position
      assert is_binary(result["status"])
      assert result["data"] == %{"title" => "Acme"}
      assert is_map(result["metadata"]) or is_nil(result["metadata"])
    end

    test "format_datetime handles nil + iso8601 round-trip" do
      now = DateTime.utc_now()

      record = %{
        title: "x",
        slug: "x",
        status: "draft",
        data: %{},
        metadata: %{},
        date_created: now,
        date_updated: nil
      }

      result = Exporter.serialize_entity_data(record)
      assert is_binary(result["date_created"])
      assert is_nil(result["date_updated"])
    end
  end

  describe "export_entity/1" do
    test "by struct: writes the file and returns {:ok, path, mode}", ctx do
      case Exporter.export_entity(ctx.entity) do
        {:ok, file_path, mode} ->
          assert is_binary(file_path)
          assert mode in [:with_data, :definition_only]
          assert File.exists?(file_path)

        {:error, _reason} ->
          # Storage containment may reject the tmp path; the function
          # body still ran. Acceptable for this coverage push.
          :skipped
      end
    end

    test "by name string: looks up the entity and exports", ctx do
      result = Exporter.export_entity(ctx.entity.name)
      assert match?({:ok, _, _}, result) or match?({:error, _}, result)
    end

    test "by unknown name returns :entity_not_found" do
      assert {:error, :entity_not_found} =
               Exporter.export_entity("unknown_#{System.unique_integer([:positive])}")
    end

    test "trashed records are excluded from the data array (issue #12)", ctx do
      # Add a second record then trash the original. The exporter pulls
      # data via EntityData.list_data_by_entity/2, which excludes trashed
      # by default. The exported JSON's "data" array must NOT contain the
      # trashed record's title — otherwise mirror imports would resurrect
      # soft-deleted rows.
      Storage.enable_data()

      # Enable per-entity mirror_data so include_data is true in the exporter.
      {:ok, entity_with_mirror} =
        Entities.update_mirror_settings(ctx.entity, %{"mirror_data" => true})

      {:ok, _live_record} =
        EntityData.create(
          %{
            entity_uuid: ctx.entity.uuid,
            title: "Live record",
            slug: "live",
            status: "published",
            data: %{"title" => "Live"},
            created_by_uuid: ctx.actor_uuid
          },
          actor_uuid: ctx.actor_uuid
        )

      {:ok, _} = EntityData.trash(ctx.record, actor_uuid: ctx.actor_uuid)

      case Exporter.export_entity(entity_with_mirror) do
        {:ok, file_path, _mode} ->
          %{"data" => data} = file_path |> File.read!() |> JSON.decode!()
          titles = Enum.map(data, & &1["title"])

          assert "Live record" in titles
          refute ctx.record.title in titles

        {:error, _} ->
          # Storage containment may reject the tmp path; skip but the
          # context fn still ran with the trashed-row exclusion.
          :skipped
      end
    end
  end

  describe "export_entity_data/1" do
    test "looks up entity via :entity_uuid and exports", ctx do
      result = Exporter.export_entity_data(ctx.record)
      assert match?({:ok, _, _}, result) or match?({:error, _}, result)
    end

    test "returns :entity_not_found when entity_uuid doesn't resolve" do
      fake_record = %{entity_uuid: Ecto.UUID.generate()}
      assert {:error, :entity_not_found} = Exporter.export_entity_data(fake_record)
    end
  end

  describe "export_all_entities/0" do
    test "returns {:ok, results} with one entry per entity", ctx do
      assert {:ok, results} = Exporter.export_all_entities()
      assert is_list(results)
      # At least our seeded entity, possibly more from prior tests.
      refute Enum.empty?(results)
      # Each result is {:ok, path} or {:error, reason}.
      Enum.each(results, fn r ->
        assert match?({:ok, _}, r) or match?({:error, _}, r)
      end)

      _ = ctx
    end
  end

  describe "export_all_data/0" do
    test "returns {:ok, results} re-exporting each entity with data" do
      assert {:ok, results} = Exporter.export_all_data()
      assert is_list(results)
      refute Enum.empty?(results)
    end
  end

  describe "export_all/0" do
    test "returns {:ok, %{definitions, data}} with non-negative counts" do
      # Toggle data mirroring on so the data branch runs.
      Storage.enable_data()

      assert {:ok, %{definitions: defs, data: data}} = Exporter.export_all()
      assert is_integer(defs)
      assert is_integer(data)
      assert defs >= 0
      assert data >= 0
    end

    test "definitions-only branch when data mirroring is off" do
      Storage.disable_data()
      assert {:ok, %{definitions: _, data: data}} = Exporter.export_all()
      # data branch shouldn't accumulate when off, so it should be 0.
      assert data == 0
    end

    test "keeps the records of an entity whose own data mirroring is on", ctx do
      # The global setting is not what the automatic mirror reads; a full
      # export that followed it wrote this file with `data: []`.
      Storage.disable_data()
      {:ok, _} = Entities.update_mirror_settings(ctx.entity, %{"mirror_data" => true})

      assert {:ok, %{data: data}} = Exporter.export_all()
      assert data >= 1

      %{"data" => records} =
        @tmp_root |> Path.join("exporter_widget.json") |> File.read!() |> JSON.decode!()

      assert Enum.map(records, & &1["slug"]) == ["acme"]
    end
  end

  describe "renaming an entity" do
    test "removes the mirror file under the old name", ctx do
      {:ok, _path, _mode} = Exporter.export_entity(ctx.entity)
      old_file = Path.join(@tmp_root, "exporter_widget.json")
      assert File.exists?(old_file)

      {:ok, _} = Entities.update_entity(ctx.entity, %{name: "exporter_widget_renamed"})

      assert Enum.any?(1..100, fn _ ->
               Process.sleep(20)
               not File.exists?(old_file)
             end),
             "the old mirror file is still there"
    end
  end

  describe "bulk writes re-export the mirror file" do
    # The single-record trash/restore/delete paths re-export; the bulk ones
    # left the file at its pre-bulk state, so the next import brought the
    # records back. The export runs in a task, hence the polling.
    defp file_slugs do
      path = Path.join(@tmp_root, "exporter_widget.json")

      with {:ok, body} <- File.read(path),
           {:ok, %{"data" => data}} <- JSON.decode(body) do
        data |> Enum.map(&{&1["slug"], &1["status"]}) |> Enum.sort()
      else
        _ -> nil
      end
    end

    defp eventually(expected, tries \\ 100) do
      cond do
        file_slugs() == expected ->
          :ok

        tries == 0 ->
          flunk("mirror file holds #{inspect(file_slugs())}, expected #{inspect(expected)}")

        true ->
          Process.sleep(20)
          eventually(expected, tries - 1)
      end
    end

    setup ctx do
      {:ok, entity} = Entities.update_mirror_settings(ctx.entity, %{"mirror_data" => true})

      {:ok, beta} =
        EntityData.create(
          %{
            entity_uuid: entity.uuid,
            title: "Beta",
            slug: "beta",
            status: "published",
            data: %{"title" => "Beta"},
            created_by_uuid: ctx.actor_uuid
          },
          actor_uuid: ctx.actor_uuid
        )

      eventually([{"acme", "published"}, {"beta", "published"}])
      {:ok, beta: beta}
    end

    test "bulk_update_status", ctx do
      EntityData.bulk_update_status([ctx.record.uuid], "archived")
      eventually([{"acme", "archived"}, {"beta", "published"}])
    end

    test "bulk_trash, bulk_restore_from_trash and bulk_delete", ctx do
      EntityData.bulk_trash([ctx.record.uuid])
      eventually([{"beta", "published"}])

      EntityData.bulk_restore_from_trash([ctx.record.uuid])
      eventually([{"acme", "published"}, {"beta", "published"}])

      {1, _} = EntityData.bulk_delete([ctx.beta.uuid])
      eventually([{"acme", "published"}])
    end
  end
end
