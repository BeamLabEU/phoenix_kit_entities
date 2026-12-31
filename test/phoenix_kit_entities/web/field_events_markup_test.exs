defmodule PhoenixKitEntities.Web.FieldEventsMarkupTest do
  @moduledoc """
  Fields that send a change event. The browser client refuses one for a field
  outside a form, and takes `phx-value-*` from the form element, never from the
  field. LiveViewTest delivers the event without a form, so the markup is
  asserted.
  """

  use PhoenixKitEntities.LiveCase, async: false

  alias PhoenixKit.Test.Fixtures
  alias PhoenixKitEntities, as: Entities
  alias PhoenixKitEntities.Test.MirrorDir

  setup do
    {:ok, actor_uuid: Ecto.UUID.generate()}
  end

  describe "import preview: the action selects" do
    setup %{conn: conn, actor_uuid: actor_uuid} do
      {:ok, _} = Entities.enable_system(actor_uuid: actor_uuid)
      dir = MirrorDir.use!(MirrorDir.path("field_events"))
      Fixtures.admin_fixture()
      name = "markup_#{System.unique_integer([:positive])}"

      File.write!(
        Path.join(dir, "#{name}.json"),
        JSON.encode!(%{
          "definition" => %{
            "name" => name,
            "display_name" => name,
            "display_name_plural" => name,
            "status" => "published",
            "fields_definition" => [%{"type" => "text", "key" => "title", "label" => "Title"}]
          },
          "data" => [
            %{"title" => "First", "slug" => "first", "status" => "published", "data" => %{}},
            %{"title" => "Second", "status" => "published", "data" => %{}}
          ]
        })
      )

      conn = put_test_scope(conn, settings_scope(user_uuid: actor_uuid))
      {:ok, view, _html} = live(conn, "/en/admin/settings/entities")
      render_hook(view, "show_import_modal", %{})

      %{view: view, name: name}
    end

    test "each sits in a form that carries the event and what it is for", %{
      view: view,
      name: name
    } do
      doc = view |> render() |> LazyHTML.from_fragment()
      count = &(doc |> LazyHTML.query(&1) |> Enum.count())

      selects = count.(~s(select[name="action"]))
      assert selects == 3

      assert count.(
               ~s(form[phx-change="set_definition_action"][phx-value-entity="#{name}"] select)
             ) ==
               1

      assert count.(
               ~s(form[phx-change="set_record_action"][phx-value-entity="#{name}"][phx-value-slug] select)
             ) == 2
    end

    test "a choice reaches the definition and the record it was made on", %{
      view: view,
      name: name
    } do
      definition = "form#import-definition-#{name}"
      first = "form#import-record-#{name}-0"
      second = "form#import-record-#{name}-1"
      chosen = fn form, value -> ~s(#{form} option[value="#{value}"][selected]) end

      view |> element(definition) |> render_change(%{"action" => "merge"})
      assert has_element?(view, chosen.(definition, "merge"))

      view |> element(second) |> render_change(%{"action" => "skip"})
      assert has_element?(view, chosen.(second, "skip"))
      assert has_element?(view, chosen.(first, "overwrite"))
    end

    # No keystroke in a submittable form announces these choices, so the
    # server has to tell the dialog that Esc would lose them.
    test "a changed choice guards the dialog, the defaults do not", %{view: view, name: name} do
      guarded = ~s(dialog#entities-import-modal[data-unsaved="true"])

      assert has_element?(view, "dialog#entities-import-modal")
      refute has_element?(view, guarded)

      view |> element("form#import-record-#{name}-1") |> render_change(%{"action" => "skip"})
      assert has_element?(view, guarded)

      render_hook(view, "hide_import_modal", %{})
      render_hook(view, "show_import_modal", %{})
      refute has_element?(view, guarded)
    end
  end

  describe "entity form: a select field's option inputs" do
    setup %{conn: conn, actor_uuid: actor_uuid} do
      {:ok, entity} =
        Entities.create_entity(
          %{
            name: "markup_options",
            display_name: "Markup Options",
            display_name_plural: "Markup Options",
            fields_definition: [%{"type" => "text", "key" => "name", "label" => "Name"}],
            status: "published",
            created_by_uuid: actor_uuid
          },
          actor_uuid: actor_uuid
        )

      conn = put_test_scope(conn, fake_scope(user_uuid: actor_uuid))
      {:ok, view, _html} = live(conn, "/en/admin/entities/#{entity.uuid}/edit")

      render_hook(view, "add_field", %{})

      render_hook(view, "update_field_form", %{
        "field" => %{"type" => "select", "label" => "Choices"}
      })

      render_hook(view, "add_option", %{})

      %{view: view}
    end

    test "the event names the option it is for", %{view: view} do
      [command] =
        view
        |> render()
        |> LazyHTML.from_fragment()
        |> LazyHTML.query(~s(form input[name="option[0]"]))
        |> LazyHTML.attribute("phx-change")

      assert [["push", %{"event" => "update_option", "value" => %{"index" => "0"}}]] =
               JSON.decode!(command)

      view
      |> element(~s(input[name="option[0]"]))
      |> render_change(%{"option" => %{"0" => "Apple"}})

      assert has_element?(view, ~s(input[name="option[0]"][value="Apple"]))
    end

    test "an event that does not name one leaves the page running", %{view: view} do
      render_hook(view, "update_option", %{
        "_target" => ["option[0]"],
        "option" => %{"0" => "Apple"}
      })

      assert has_element?(view, ~s(input[name="option[0]"][value=""]))
    end
  end
end
