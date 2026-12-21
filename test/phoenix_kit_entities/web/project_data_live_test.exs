defmodule PhoenixKitEntities.Web.ProjectDataLiveTest do
  @moduledoc """
  The Data tab is embedded by the projects hub, which passes the page's
  language in the session.
  """

  use PhoenixKitEntities.LiveCase, async: false

  alias PhoenixKit.Modules.Languages
  alias PhoenixKit.Settings
  alias PhoenixKit.Utils.Date, as: UtilsDate
  alias PhoenixKit.Utils.Routes
  alias PhoenixKitEntities, as: Entities
  alias PhoenixKitEntities.EntityData
  alias PhoenixKitEntities.Test.Repo
  alias PhoenixKitEntities.Web.ProjectDataLive

  setup do
    actor_uuid = Ecto.UUID.generate()

    {:ok, entity} =
      Entities.create_entity(
        %{
          name: "project_tab",
          display_name: "Project Tab",
          display_name_plural: "Project Tabs",
          fields_definition: [%{"type" => "text", "key" => "name", "label" => "Name"}],
          status: "published",
          created_by_uuid: actor_uuid
        },
        actor_uuid: actor_uuid
      )

    {:ok, record} =
      EntityData.create(
        %{
          entity_uuid: entity.uuid,
          title: "First",
          slug: "first",
          status: "published",
          data: %{},
          created_by_uuid: actor_uuid
        },
        actor_uuid: actor_uuid
      )

    session = %{
      "project_uuid" => Ecto.UUID.generate(),
      "config" => %{"entity_uuid" => entity.uuid},
      "locale" => "ru-RU"
    }

    {:ok, entity: entity, record: record, session: session}
  end

  test "speaks the language the host page passes, dates included", %{conn: conn} = ctx do
    {:ok, _view, html} = live_isolated(conn, ProjectDataLive, session: ctx.session)

    assert html =~ "Опубликован"
    assert html =~ UtilsDate.format_date_with_user_format(ctx.record.date_updated)
    refute html =~ Calendar.strftime(ctx.record.date_updated, "%b %-d, %Y")
  end

  test "reads the date format once, not once per row", %{conn: conn} = ctx do
    one_row =
      count_settings_queries(fn -> live_isolated(conn, ProjectDataLive, session: ctx.session) end)

    for n <- 1..5 do
      {:ok, _} =
        EntityData.create(%{
          entity_uuid: ctx.entity.uuid,
          title: "Extra #{n}",
          slug: "extra-#{n}",
          status: "published",
          data: %{},
          created_by_uuid: ctx.record.created_by_uuid
        })
    end

    six_rows =
      count_settings_queries(fn -> live_isolated(conn, ProjectDataLive, session: ctx.session) end)

    assert one_row > 0
    assert six_rows == one_row
  end

  test "a date is the site's day, not the UTC one", %{conn: conn} = ctx do
    {:ok, _} = Settings.update_setting("time_zone", "3")

    ctx.record
    |> Ecto.Changeset.change(date_updated: ~U[2026-03-10 23:30:00Z])
    |> Repo.update!()

    {:ok, _view, html} = live_isolated(conn, ProjectDataLive, session: ctx.session)

    assert html =~ "2026-03-11"
    refute html =~ "2026-03-10"
  end

  # `Routes.path/1` takes the language from core's Gettext backend, which the
  # connected process never has: the links name the language themselves.
  test "its links keep the page's language once connected", %{conn: conn} = ctx do
    {:ok, _} = Languages.enable_system()
    {:ok, _} = Languages.add_language("ru")

    {:ok, view, _html} = live_isolated(conn, ProjectDataLive, session: ctx.session)

    for path <- ["/data", "/data/new", "/data/#{ctx.record.uuid}"] do
      href = Routes.path("/admin/entities/project_tab#{path}", locale: "ru")

      assert href =~ "/ru/admin/entities/project_tab"
      assert has_element?(view, ~s|a[href="#{href}"]|)
    end
  end

  test "names the entity and its records in the page's language", %{conn: conn} = ctx do
    {:ok, _} =
      Entities.update_entity(ctx.entity, %{
        settings: %{"translations" => %{"ru-RU" => %{"display_name_plural" => "Вкладки"}}}
      })

    {:ok, _} =
      EntityData.update_data(ctx.record, %{
        data: %{
          "_primary_language" => "en-US",
          "en-US" => %{"name" => "First"},
          "ru-RU" => %{"_title" => "Первый"}
        }
      })

    {:ok, view, _html} = live_isolated(conn, ProjectDataLive, session: ctx.session)

    assert has_element?(view, "h3", "Вкладки")
    assert has_element?(view, "td a", "Первый")
  end

  test "a session without a language renders the primary one", %{conn: conn} = ctx do
    session = Map.delete(ctx.session, "locale")

    {:ok, view, _html} = live_isolated(conn, ProjectDataLive, session: session)

    assert has_element?(view, "h3", "Project Tabs")
    assert has_element?(view, "td a", "First")
  end

  # The static render runs in the host page's process (here, the test's).
  test "leaves a process with no locale without one", %{conn: conn} = ctx do
    refute Process.get(Gettext)
    refute Process.get(PhoenixKitEntities.Gettext)

    {:ok, _view, html} = live_isolated(conn, ProjectDataLive, session: ctx.session)

    assert html =~ "Опубликован"
    assert Process.get(PhoenixKitEntities.Gettext) == nil
  end

  # A connected mount that finds a locale already set keeps it. Called directly,
  # so the process can be given one first.
  test "a connected mount keeps the process's global locale", ctx do
    Process.put(Gettext, "et")
    socket = %Phoenix.LiveView.Socket{transport_pid: self()}

    {:ok, _socket} = ProjectDataLive.mount(%{}, ctx.session, socket)

    assert Gettext.get_locale(PhoenixKitEntities.Gettext) == "et"
  end

  # Gettext never reads another backend's locale, so core's alone would leave
  # this module's strings in the default language.
  test "a locale set on core's backend alone does not stand in for this module's", ctx do
    Process.put(PhoenixKitWeb.Gettext, "et")
    socket = %Phoenix.LiveView.Socket{transport_pid: self()}

    {:ok, _socket} = ProjectDataLive.mount(%{}, ctx.session, socket)

    assert Gettext.get_locale(PhoenixKitEntities.Gettext) == "ru"
    assert Gettext.get_locale(PhoenixKitWeb.Gettext) == "et"
  end

  test "loads only the rows it shows, and counts the rest", ctx do
    # 51 with the one from setup; a trashed record is in neither number.
    for n <- 1..51 do
      {:ok, record} =
        EntityData.create(%{
          entity_uuid: ctx.entity.uuid,
          title: "Row #{n}",
          slug: "row-#{n}",
          status: "published",
          data: %{},
          created_by_uuid: ctx.record.created_by_uuid
        })

      if n == 51, do: {:ok, _} = EntityData.trash(record)
    end

    test_pid = self()
    ref = make_ref()

    :telemetry.attach(
      {__MODULE__, ref},
      [:phoenix_kit_entities, :test, :repo, :query],
      fn _event, _measurements, metadata, _config ->
        with "phoenix_kit_entity_data" <- metadata.source,
             {:ok, %{num_rows: rows}} <- metadata.result,
             do: send(test_pid, {ref, rows})
      end,
      nil
    )

    {:ok, socket} =
      try do
        ProjectDataLive.mount(%{}, ctx.session, %Phoenix.LiveView.Socket{})
      after
        :telemetry.detach({__MODULE__, ref})
      end

    assert length(socket.assigns.records) == 50
    assert socket.assigns.total == 51
    assert_received {^ref, 50}
    assert_received {^ref, 1}
    refute_received {^ref, _rows}
  end

  # Queries that ask for the `date_format` setting, from any process: the
  # connected LiveView queries in its own.
  defp count_settings_queries(fun) do
    test_pid = self()
    ref = make_ref()

    :telemetry.attach(
      {__MODULE__, ref},
      [:phoenix_kit_entities, :test, :repo, :query],
      fn _event, _measurements, metadata, _config ->
        if metadata.params |> List.wrap() |> List.flatten() |> Enum.member?("date_format"),
          do: send(test_pid, ref)
      end,
      nil
    )

    try do
      {:ok, _view, _html} = fun.()
    after
      :telemetry.detach({__MODULE__, ref})
    end

    drain(ref, 0)
  end

  defp drain(ref, count) do
    receive do
      ^ref -> drain(ref, count + 1)
    after
      0 -> count
    end
  end
end
