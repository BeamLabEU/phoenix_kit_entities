defmodule PhoenixKitEntities.Web.LabelWrapTest do
  @moduledoc """
  daisyUI's `.label` is `white-space: nowrap`: a long caption or explanation
  inside one stays on a single line, runs out of its card and widens the page.
  These check the classes in the rendered markup, not the layout.
  """
  use PhoenixKitEntities.LiveCase, async: false

  require Phoenix.LiveViewTest

  alias PhoenixKit.Modules.Languages
  alias PhoenixKit.Test.Fixtures
  alias PhoenixKitEntities, as: Entities
  alias PhoenixKitEntities.Components.{EntityForm, LiveDataForm}
  alias PhoenixKitEntities.{EntityData, FormBuilder}
  alias PhoenixKitEntities.Web.CoreLabels

  @types ~w(text textarea email url rich_text number decimal boolean date select radio
            checkbox image video file relation)

  @long "A long explanation that an administrator typed for this field, longer than a phone"

  defp field(type) do
    %{
      "type" => type,
      "key" => "field_#{type}",
      "label" => "Label of the #{type} field",
      "description" => @long,
      "options" => ["One", "Two"]
    }
  end

  defp unwrapped(labels) do
    labels
    |> Enum.reject(fn label ->
      label |> LazyHTML.attribute("class") |> Enum.any?(&(&1 =~ "whitespace-normal"))
    end)
    |> Enum.map(&LazyHTML.to_html/1)
  end

  defp labels(document), do: document |> LazyHTML.query("label.label") |> Enum.to_list()

  # The labels that carry an explanation: those are the long ones.
  defp explanations(document) do
    document
    |> labels()
    |> Enum.filter(&(&1 |> LazyHTML.query("p, span.fieldset-label") |> Enum.count() > 0))
  end

  # `<.translatable_field>` draws its own hint: it wraps from the core release
  # that brings `wrap_label`, and this module cannot wrap it before that.
  @core_hints ["Singular form (e.g.", "Plural form (e.g.", "snake_case identifier used"]

  defp without_core_hints(labels) do
    if CoreLabels.wraps?() do
      labels
    else
      Enum.reject(labels, &String.contains?(LazyHTML.text(&1), @core_hints))
    end
  end

  defp document(view), do: view |> render() |> LazyHTML.from_fragment()

  defp count(document, selector), do: document |> LazyHTML.query(selector) |> Enum.count()

  defp create_entity(admin, overrides) do
    {:ok, entity} =
      Entities.create_entity(
        Map.merge(
          %{
            name: "label_wrap",
            display_name: "Label Wrap",
            display_name_plural: "Label Wraps",
            status: "published",
            fields_definition: [field("text")],
            created_by_uuid: admin.uuid
          },
          overrides
        ),
        actor_uuid: admin.uuid
      )

    entity
  end

  setup do
    {:ok, _} = PhoenixKit.Settings.update_boolean_setting("entities_enabled", true)
    {:ok, admin: Fixtures.admin_fixture()}
  end

  describe "fields built by the form builder" do
    for type <- @types do
      test "every label of a #{type} field wraps" do
        changeset = Ecto.Changeset.cast(%EntityData{data: %{}}, %{}, [])

        labels =
          field(unquote(type))
          |> FormBuilder.build_field(changeset)
          |> Phoenix.LiveViewTest.rendered_to_string()
          |> LazyHTML.from_fragment()
          |> labels()

        # The caption and the description at least.
        assert length(labels) >= 2
        assert unwrapped(labels) == []
      end
    end

    test "the public form's labels wrap", %{admin: admin} do
      entity =
        create_entity(admin, %{
          fields_definition: [field("text"), field("rich_text")],
          settings: %{
            "public_form_enabled" => true,
            "public_form_fields" => ["field_text", "field_rich_text"]
          }
        })

      labels =
        Phoenix.LiveViewTest.render_component(&EntityForm.render/1,
          attributes: %{"entity_slug" => entity.name},
          content: nil,
          variant: "default"
        )
        |> LazyHTML.from_fragment()
        |> labels()

      assert length(labels) >= 4
      assert unwrapped(labels) == []
    end

    test "the labels of the live data form wrap" do
      entity = %PhoenixKitEntities{
        uuid: Ecto.UUID.generate(),
        fields_definition: [field("text"), field("boolean")]
      }

      record = %EntityData{
        uuid: Ecto.UUID.generate(),
        entity_uuid: entity.uuid,
        entity: entity,
        title: "Survey",
        status: "published",
        data: %{}
      }

      labels =
        Phoenix.LiveViewTest.render_component(LiveDataForm, %{
          id: "label-wrap",
          record: record,
          mode: :edit,
          lang: nil,
          actor: nil,
          submit_label: nil
        })
        |> LazyHTML.from_fragment()
        |> labels()

      assert length(labels) >= 4
      assert unwrapped(labels) == []
    end
  end

  test "the record form's captions wrap", %{conn: conn, admin: admin} do
    create_entity(admin, %{})
    conn = put_test_scope(conn, fake_scope(user_uuid: admin.uuid))
    {:ok, view, _html} = live(conn, "/en/admin/entities/label_wrap/data/new")

    # The slug's caption, with the button that generates one.
    assert has_element?(view, "label.whitespace-normal[for='phoenix_kit_entity_data_slug']")

    explanations = view |> document() |> explanations()
    # The slug's hint and the field's description.
    assert length(explanations) >= 2
    assert unwrapped(explanations) == []

    # The row of buttons under the form goes over to a second line, and so
    # does each of its groups.
    assert has_element?(
             view,
             "div.flex-wrap.justify-between > div.flex-wrap > button[phx-click='reset']"
           )
  end

  describe "the entity editor" do
    setup %{conn: conn, admin: admin} do
      entity =
        create_entity(admin, %{
          settings: %{"public_form_enabled" => true, "public_form_fields" => ["field_text"]}
        })

      scope =
        fake_scope(
          user_uuid: admin.uuid,
          permissions: ["entities", Entities.settings_permission()]
        )

      conn = put_test_scope(conn, scope)
      {:ok, view, _html} = live(conn, "/en/admin/entities/#{entity.uuid}/edit")
      {:ok, view: view}
    end

    test "the explanations beside the switches wrap", %{view: view} do
      beside_switches =
        view
        |> document()
        |> explanations()
        |> Enum.filter(&(&1 |> LazyHTML.query("p") |> Enum.count() > 0))

      assert length(beside_switches) == 10
      assert unwrapped(beside_switches) == []

      # The text beside the switch may also shrink in its row.
      for label <- beside_switches do
        assert label |> LazyHTML.query("input + div.min-w-0 > p") |> Enum.count() > 0,
               LazyHTML.to_html(label)
      end
    end

    test "the rows of buttons go over to a second line", %{view: view} do
      # The two save buttons, above the form and under it.
      assert view |> document() |> count("button[name='return_to_list']") == 2
      assert view |> document() |> count("div.flex-wrap > button[name='return_to_list']") == 2

      assert has_element?(
               view,
               "div.flex-wrap.justify-between > div.flex-wrap > button[phx-click='reset']"
             )

      # The headings of the cards that carry a button.
      assert has_element?(view, "div.flex-wrap > button[phx-click='add_field']")
      assert has_element?(view, "div.flex-wrap > button[phx-click='export_entity_now']")
      assert view |> document() |> count("div.card-body > div.flex-wrap.justify-between") == 2
    end

    test "the captions under the settings wrap", %{view: view} do
      assert has_element?(view, "label.whitespace-normal", "Form Description (Optional)")
      explanations = view |> document() |> explanations() |> without_core_hints()
      assert explanations != []
      assert unwrapped(explanations) == []
    end

    test "the captions of a file field's limits wrap", %{view: view} do
      render_hook(view, "add_field", %{})
      render_hook(view, "update_field_form", %{"field" => %{"type" => "file", "label" => "Docs"}})

      assert has_element?(view, "label.whitespace-normal", "Max File Size (MB)")
      assert has_element?(view, "label.whitespace-normal", "Accepted File Types")
    end

    for type <- ~w(text file relation select) do
      test "the field window's explanations wrap for a #{type} field", %{view: view} do
        render_hook(view, "add_field", %{})

        render_hook(view, "update_field_form", %{
          "field" => %{"type" => unquote(type), "label" => "Choices"}
        })

        explanations = view |> document() |> explanations() |> without_core_hints()
        assert explanations != []
        assert unwrapped(explanations) == []

        # The key's caption carries the button that generates it.
        assert has_element?(
                 view,
                 "label.label.whitespace-normal button[phx-click='generate_field_key']"
               )
      end
    end

    test "the switches in the field window wrap", %{view: view} do
      render_hook(view, "add_field", %{})

      for {type, name} <- [{"relation", "allow_multiple"}, {"select", "allow_other"}] do
        render_hook(view, "update_field_form", %{"field" => %{"type" => type}})

        assert has_element?(
                 view,
                 "label.label.whitespace-normal input[name='field[#{name}]']"
               ),
               name
      end
    end
  end

  # Stand-ins for a later core: what `wraps?/1` must survive.
  defmodule NoComponents do
  end

  defmodule RenamedComponent do
    def __components__, do: %{localized_field: %{attrs: [%{name: :wrap_label}]}}
  end

  defmodule WrappingComponent do
    def __components__, do: %{translatable_field: %{attrs: [%{name: :wrap_label}]}}
  end

  test "asking core what it declares never brings a form down" do
    refute CoreLabels.wraps?(NoComponents)
    refute CoreLabels.wraps?(RenamedComponent)
    refute CoreLabels.wraps?(NoSuchCoreModule)
    assert CoreLabels.wraps?(WrappingComponent)
  end

  # With several languages the title and slug fields are core's
  # `<.translatable_field>`. It is asked to wrap its caption only where core
  # has the attribute: elsewhere it would be rendered on the `<input>`.
  describe "translatable fields" do
    setup %{conn: conn, admin: admin} do
      {:ok, _} = Languages.enable_system()
      {:ok, _} = Languages.add_language("de-DE")

      entity = create_entity(admin, %{})
      conn = put_test_scope(conn, fake_scope(user_uuid: admin.uuid))
      {:ok, conn: conn, entity: entity}
    end

    test "the record form's slug caption", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/en/admin/entities/label_wrap/data/new")

      assert has_element?(view, "button[phx-click='generate_slug']")
      assert has_element?(view, "label[for='phoenix_kit_entity_data_slug']")
      refute render(view) =~ "wrap_label"
    end

    test "the entity editor's name fields", %{conn: conn, entity: entity} do
      {:ok, view, _html} = live(conn, "/en/admin/entities/#{entity.uuid}/edit")

      assert has_element?(view, "button[phx-click='generate_entity_slug']")
      refute render(view) =~ "wrap_label"
    end

    @tag skip: !CoreLabels.wraps?() && "this core's translatable_field has no wrap_label"
    test "the captions wrap on a core that can", %{conn: conn, entity: entity} do
      {:ok, record_form, _html} = live(conn, "/en/admin/entities/label_wrap/data/new")

      assert has_element?(
               record_form,
               "label.whitespace-normal[for='phoenix_kit_entity_data_slug']"
             )

      {:ok, editor, _html} = live(conn, "/en/admin/entities/#{entity.uuid}/edit")

      for field <- ~w(display_name display_name_plural name description) do
        assert has_element?(editor, "label.whitespace-normal[for='entities_#{field}']"), field
      end
    end

    test "every one of them is told to wrap its caption" do
      for {file, calls} <- [{"data_form.ex", 2}, {"entity_form.ex", 4}] do
        source =
          File.read!(Path.expand("../../../lib/phoenix_kit_entities/web/#{file}", __DIR__))

        # The opening tag of each call: the slot and closing tags come after it.
        tags =
          ~r/<\.translatable_field\n.*?\n\s*\/?>\n/s
          |> Regex.scan(source)
          |> Enum.map(&hd/1)

        assert length(tags) == calls, file

        for tag <- tags, do: assert(tag =~ "{wrap_label()}", "#{file}: #{tag}")
      end
    end
  end
end
