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

  test "speaks the language the host page passes, dates included", %{conn: conn} do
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

    {:ok, _view, html} =
      live_isolated(conn, ProjectDataLive,
        session: %{
          "project_uuid" => Ecto.UUID.generate(),
          "config" => %{"entity_uuid" => entity.uuid},
          "locale" => "ru-RU"
        }
      )

    assert html =~ "Опубликован"
    assert html =~ UtilsDate.format_date_with_user_format(record.date_updated)
    refute html =~ Calendar.strftime(record.date_updated, "%b %-d, %Y")
  end
end
