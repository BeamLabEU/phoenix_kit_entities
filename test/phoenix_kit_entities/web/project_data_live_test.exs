defmodule PhoenixKitEntities.Web.ProjectDataLiveTest do
  @moduledoc """
  The Data tab is embedded by the projects hub, which passes the page's
  language in the session.
  """

  use PhoenixKitEntities.LiveCase, async: false

  alias PhoenixKit.Modules.Languages
  alias PhoenixKit.Utils.Date, as: UtilsDate
  alias PhoenixKit.Utils.Routes
  alias PhoenixKitEntities, as: Entities
  alias PhoenixKitEntities.EntityData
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
  for {label, key} <- [{"the global key", Gettext}, {"core's backend", PhoenixKitWeb.Gettext}] do
    test "a connected mount keeps a locale set on #{label}", ctx do
      Process.put(unquote(key), "et")
      socket = %Phoenix.LiveView.Socket{transport_pid: self()}

      {:ok, _socket} = ProjectDataLive.mount(%{}, ctx.session, socket)

      assert Process.get(PhoenixKitEntities.Gettext) == nil
    end
  end
end
