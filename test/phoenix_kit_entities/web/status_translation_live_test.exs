defmodule PhoenixKitEntities.Web.StatusTranslationLiveTest do
  @moduledoc """
  Status and field-type values reach the user as translated labels, never as
  the stored strings.
  """

  use PhoenixKitEntities.LiveCase, async: false

  alias PhoenixKitEntities, as: Entities
  alias PhoenixKitEntities.Web.DataNavigator

  setup do
    actor_uuid = Ecto.UUID.generate()
    published = create_entity(actor_uuid, "status_pub", "published")
    archived = create_entity(actor_uuid, "status_arch", "archived")

    {:ok, published: published, archived: archived, actor_uuid: actor_uuid}
  end

  defp create_entity(actor_uuid, name, status) do
    {:ok, entity} =
      Entities.create_entity(
        %{
          name: name,
          display_name: Macro.camelize(name),
          display_name_plural: Macro.camelize(name) <> " records",
          fields_definition: [%{"type" => "text", "key" => "name", "label" => "Name"}],
          status: status,
          created_by_uuid: actor_uuid
        },
        actor_uuid: actor_uuid
      )

    entity
  end

  defp admin_conn(conn, ctx, locale) do
    conn
    |> put_test_scope(fake_scope(user_uuid: ctx.actor_uuid))
    |> with_gettext_locale(locale)
  end

  describe "entity list" do
    for {locale, published_label, archived_label} <- [
          {"ru", "Опубликован", "Архивирован"},
          {"et", "Avaldatud", "Arhiveeritud"},
          {"de", "Veröffentlicht", "Archiviert"},
          {"fr", "Publié", "Archivé"}
        ] do
      test "shows the translated status in the table and on the cards (#{locale})",
           %{conn: conn} = ctx do
        {:ok, view, _html} = live(admin_conn(conn, ctx, unquote(locale)), "/en/admin/entities")

        for {entity, label, raw} <- [
              {ctx.published, unquote(published_label), "Published"},
              {ctx.archived, unquote(archived_label), "Archived"}
            ],
            row <- [
              "#entities-table-body tr[data-id='#{entity.uuid}']",
              "#entities-cards [data-id='#{entity.uuid}']"
            ] do
          assert has_element?(view, "#{row} span.badge", label)
          refute has_element?(view, "#{row} span.badge", raw)
        end
      end
    end
  end

  describe "an entity that stops being published in another session" do
    for {status, message} <- [
          {"archived", "Сущность «StatusPub» была архивирована в другой сессии."},
          {"draft", "Сущность «StatusPub» была снята с публикации в другой сессии."}
        ] do
      test "record list says so in the page language (#{status})", %{conn: conn} = ctx do
        conn = admin_conn(conn, ctx, "ru")
        {:ok, view, _html} = live(conn, "/en/admin/entities/status_pub/data")

        {:ok, _} = Entities.update_entity(ctx.published, %{status: unquote(status)})

        {_path, flash} = assert_redirect(view)
        assert flash["warning"] == unquote(message)
      end
    end

    test "record form says so in the page language", %{conn: conn} = ctx do
      conn = admin_conn(conn, ctx, "ru")
      {:ok, view, _html} = live(conn, "/en/admin/entities/status_pub/data/new")

      {:ok, _} = Entities.update_entity(ctx.published, %{status: "archived"})

      {_path, flash} = assert_redirect(view)
      assert flash["warning"] == "Сущность «StatusPub» была архивирована в другой сессии."
    end

    test "watching the entity form says so in the page language", %{conn: conn} = ctx do
      conn = admin_conn(conn, ctx, "ru")
      {:ok, view, _html} = live(conn, "/en/admin/entities/#{ctx.published.uuid}/edit")

      # Only a spectator follows another session's save.
      :sys.replace_state(view.pid, fn state ->
        %{state | socket: Phoenix.Component.assign(state.socket, :lock_owner?, false)}
      end)

      {:ok, _} = Entities.update_entity(ctx.published, %{status: "draft"})

      {_path, flash} = assert_redirect(view)

      assert flash["warning"] ==
               "Сущность «StatusPub» была снята с публикации в другой сессии."
    end
  end

  describe "record card preview" do
    test "shows a boolean as Yes/No in the page language" do
      preview =
        Gettext.with_locale(PhoenixKitEntities.Gettext, "ru", fn ->
          DataNavigator.format_data_preview(%{
            "active" => true,
            "hidden" => false
          })
        end)

      assert preview == "active: Да • hidden: Нет"
    end
  end

  describe "field type in the entity form" do
    test "a choice field without options names the type as the picker does",
         %{conn: conn} = ctx do
      conn = admin_conn(conn, ctx, "ru")
      {:ok, view, _html} = live(conn, "/en/admin/entities/#{ctx.published.uuid}/edit")

      render_hook(view, "add_field", %{})

      html =
        render_hook(view, "save_field", %{
          "field" => %{"type" => "select", "key" => "size", "label" => "Size"}
        })

      assert html =~ "Тип поля &#39;Выпадающий список&#39; требует как минимум одного варианта"
      refute html =~ "Тип поля &#39;select&#39;"
    end
  end
end
