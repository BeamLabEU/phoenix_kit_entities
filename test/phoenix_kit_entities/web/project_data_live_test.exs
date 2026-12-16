defmodule PhoenixKitEntities.Web.ProjectDataLiveTest do
  @moduledoc """
  The Data tab is embedded by the projects hub, which passes the page's
  language in the session.
  """

  use PhoenixKitEntities.LiveCase, async: false

  alias PhoenixKit.Utils.Date, as: UtilsDate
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

    {:ok, record: record, session: session}
  end

  test "speaks the language the host page passes, dates included", %{conn: conn} = ctx do
    {:ok, _view, html} = live_isolated(conn, ProjectDataLive, session: ctx.session)

    assert html =~ "Опубликован"
    assert html =~ UtilsDate.format_date_with_user_format(ctx.record.date_updated)
    refute html =~ Calendar.strftime(ctx.record.date_updated, "%b %-d, %Y")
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
