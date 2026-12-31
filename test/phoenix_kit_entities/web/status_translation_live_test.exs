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
    for {locale, status, message} <- [
          {"ru", "archived", "Сущность «StatusPub» была архивирована в другой сессии."},
          {"ru", "draft", "Сущность «StatusPub» была снята с публикации в другой сессии."},
          {"et", "archived", "Üksus „StatusPub” arhiveeriti teises seansis."},
          {"et", "draft", "Üksuse „StatusPub” avaldamine tühistati teises seansis."},
          {"de", "archived",
           "Die Entität „StatusPub“ wurde in einer anderen Sitzung archiviert."},
          {"de", "draft",
           "Die Veröffentlichung der Entität „StatusPub“ wurde in einer anderen Sitzung zurückgezogen."},
          {"fr", "archived", "L'entité « StatusPub » a été archivée dans une autre session."},
          {"fr", "draft", "L'entité « StatusPub » a été dépubliée dans une autre session."}
        ] do
      test "record list says so in the page language (#{locale}, #{status})",
           %{conn: conn} = ctx do
        conn = admin_conn(conn, ctx, unquote(locale))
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

    test "watching the entity form names the entity in the page language", %{conn: conn} = ctx do
      {:ok, entity} =
        Entities.update_entity(ctx.published, %{
          settings: %{"translations" => %{"ru-RU" => %{"display_name" => "Статьи"}}}
        })

      conn =
        conn
        |> admin_conn(ctx, "ru")
        |> Plug.Test.init_test_session(%{"phoenix_kit_test_locale" => "ru-RU"})

      {:ok, view, _html} = live(conn, "/en/admin/entities/#{entity.uuid}/edit")

      :sys.replace_state(view.pid, fn state ->
        %{state | socket: Phoenix.Component.assign(state.socket, :lock_owner?, false)}
      end)

      {:ok, _} = Entities.update_entity(entity, %{status: "archived"})

      {_path, flash} = assert_redirect(view)
      assert flash["warning"] == "Сущность «Статьи» была архивирована в другой сессии."
    end
  end

  # Only leaving "published" sends the viewer away. A draft or archived entity
  # that is saved again was not unpublished by anybody, and the page it is open
  # on keeps working.
  describe "an entity that was not published and is saved again" do
    for status <- ["draft", "archived"] do
      test "record list stays open (#{status})", %{conn: conn} = ctx do
        entity = create_entity(ctx.actor_uuid, "status_kept", unquote(status))
        conn = admin_conn(conn, ctx, "en")
        {:ok, view, _html} = live(conn, "/en/admin/entities/status_kept/data")

        {:ok, _} = Entities.update_entity(entity, %{display_name_plural: "Renamed records"})

        refute render(view) =~ "in another session"
        assert page_title(view) =~ "Renamed records"
      end

      test "record form stays open (#{status})", %{conn: conn} = ctx do
        entity = create_entity(ctx.actor_uuid, "status_kept", unquote(status))
        conn = admin_conn(conn, ctx, "en")
        {:ok, view, _html} = live(conn, "/en/admin/entities/status_kept/data/new")

        {:ok, _} = Entities.update_entity(entity, %{display_name: "Renamed"})

        assert render(view) =~ "Entity schema updated. Form revalidated."
        refute render(view) =~ "in another session"
      end

      test "a spectator of the entity form stays on it (#{status})", %{conn: conn} = ctx do
        entity = create_entity(ctx.actor_uuid, "status_kept", unquote(status))
        conn = admin_conn(conn, ctx, "en")
        {:ok, view, _html} = live(conn, "/en/admin/entities/#{entity.uuid}/edit")

        :sys.replace_state(view.pid, fn state ->
          %{state | socket: Phoenix.Component.assign(state.socket, :lock_owner?, false)}
        end)

        {:ok, _} = Entities.update_entity(entity, %{display_name: "Renamed"})

        assert render(view) =~ "Entity updated in another session."
      end
    end

    test "a draft entity that is archived says nothing about unpublishing",
         %{conn: conn} = ctx do
      entity = create_entity(ctx.actor_uuid, "status_kept", "draft")
      conn = admin_conn(conn, ctx, "en")
      {:ok, view, _html} = live(conn, "/en/admin/entities/status_kept/data")

      {:ok, _} = Entities.update_entity(entity, %{status: "archived"})

      refute render(view) =~ "in another session"
    end
  end

  describe "record card preview" do
    for {locale, yes, no} <- [
          {"ru", "Да", "Нет"},
          {"et", "Jah", "Ei"},
          {"de", "Ja", "Nein"},
          {"fr", "Oui", "Non"}
        ] do
      test "shows a boolean as Yes/No in the page language (#{locale})" do
        preview =
          Gettext.with_locale(PhoenixKitEntities.Gettext, unquote(locale), fn ->
            DataNavigator.format_data_preview(%{"active" => true, "hidden" => false})
          end)

        assert preview == "active: #{unquote(yes)} • hidden: #{unquote(no)}"
      end
    end
  end

  describe "field type in the entity form" do
    for {locale, message} <- [
          {"ru", "Тип поля «Выпадающий список» требует как минимум одного варианта"},
          {"et", "Välja tüüp „Rippmenüü” nõuab vähemalt ühte valikut"},
          {"de", "Der Feldtyp „Auswahlliste“ benötigt mindestens eine Option"},
          {"fr", "Le type de champ « Liste déroulante » nécessite au moins une option"}
        ] do
      test "a choice field without options names the type as the picker does (#{locale})",
           %{conn: conn} = ctx do
        conn = admin_conn(conn, ctx, unquote(locale))
        {:ok, view, _html} = live(conn, "/en/admin/entities/#{ctx.published.uuid}/edit")

        render_hook(view, "add_field", %{})

        html =
          render_hook(view, "save_field", %{
            "field" => %{"type" => "select", "key" => "size", "label" => "Size"}
          })

        assert html =~ unquote(message)
      end
    end
  end

  # The strings the status, field-type and settings-failure spots render.
  @rendered_msgids [
    "Published",
    "Draft",
    "Archived",
    "In trash",
    "Trashed",
    "Unknown",
    "Yes",
    "No",
    "Status updated to %{status}",
    "Entity '%{name}' was archived in another session.",
    "Entity '%{name}' was unpublished in another session.",
    "Field type '%{type}' requires at least one option",
    "Field type '%{type}' requires options",
    "Select Dropdown",
    "Radio Buttons",
    "Checkboxes",
    "Decimal",
    "Exact decimal number — money, rates, anything that must not round",
    "Failed to enable entities: %{reason}",
    "Failed to disable entities: %{reason}",
    "Entities system enabled successfully",
    "Entities system disabled successfully",
    "Nothing was imported: %{reason}",
    "a record is not valid (%{errors})"
  ]

  describe "catalogues" do
    for locale <- ["et", "ru", "uk", "de", "fr"] do
      test "translate every string these spots render (#{locale})" do
        bindings = %{name: "x", status: "x", type: "x", reason: "x", errors: "x"}

        untranslated =
          Gettext.with_locale(PhoenixKitEntities.Gettext, unquote(locale), fn ->
            Enum.filter(@rendered_msgids, fn msgid ->
              english =
                Regex.replace(~r/%{\w+}/, msgid, "x")

              Gettext.gettext(PhoenixKitEntities.Gettext, msgid, bindings) == english
            end)
          end)

        assert untranslated == []
      end
    end
  end
end
