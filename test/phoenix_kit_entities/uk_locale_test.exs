defmodule PhoenixKitEntities.UkLocaleTest do
  @moduledoc """
  Pins the Ukrainian (`uk`) catalogue, which is a full one: the same msgids as
  `default.pot`, the same `%{...}` bindings, three plural forms and live
  lookups through the module's backend.

  `gettext_catalogue_test.exs` already rejects fuzzy and empty entries.
  """

  use ExUnit.Case, async: true

  @backend PhoenixKitEntities.Gettext
  @gettext_dir Path.expand("../../priv/gettext", __DIR__)
  @pot_path Path.join(@gettext_dir, "default.pot")
  @uk_path Path.join([@gettext_dir, "uk", "LC_MESSAGES", "default.po"])

  defp messages(path), do: Expo.PO.parse_file!(path).messages

  defp text(iodata), do: IO.iodata_to_binary(iodata)

  defp ids(messages) do
    MapSet.new(messages, fn
      %Expo.Message.Singular{msgid: id} -> {:singular, text(id)}
      %Expo.Message.Plural{msgid: id, msgid_plural: plural} -> {:plural, text(id), text(plural)}
    end)
  end

  defp bindings(iodata) do
    ~r/%\{\w+\}/ |> Regex.scan(text(iodata)) |> List.flatten() |> MapSet.new()
  end

  test "carries exactly the msgids of default.pot" do
    pot = ids(messages(@pot_path))
    uk = ids(messages(@uk_path))

    assert MapSet.size(pot) > 0
    assert MapSet.difference(pot, uk) == MapSet.new()
    assert MapSet.difference(uk, pot) == MapSet.new()
  end

  test "keeps every binding of the msgid" do
    mismatched =
      for message <- messages(@uk_path),
          {id, forms} =
            (case message do
               %Expo.Message.Singular{msgid: id, msgstr: str} -> {id, [str]}
               %Expo.Message.Plural{msgid_plural: id, msgstr: forms} -> {id, Map.values(forms)}
             end),
          Enum.any?(forms, &(bindings(&1) != bindings(id))),
          do: text(id)

    assert mismatched == []
  end

  test "gives every plural entry three forms under the Ukrainian rule" do
    po = Expo.PO.parse_file!(@uk_path)
    assert [header] = Expo.Messages.get_header(po, "Plural-Forms")
    assert {:ok, plural_forms} = Expo.PluralForms.parse(header)
    assert plural_forms.nplurals == 3

    index = &Expo.PluralForms.index(plural_forms, &1)

    for n <- [1, 21, 101], do: assert(index.(n) == 0, "n=#{n}")
    for n <- [2, 3, 4, 22, 24, 102], do: assert(index.(n) == 1, "n=#{n}")
    for n <- [0, 5, 11, 12, 14, 20, 25, 111], do: assert(index.(n) == 2, "n=#{n}")

    plurals = for %Expo.Message.Plural{} = message <- po.messages, do: message

    assert plurals != []
    assert Enum.all?(plurals, &(Map.keys(&1.msgstr) == [0, 1, 2]))
  end

  test "resolves known strings through the backend" do
    Gettext.with_locale(@backend, "uk", fn ->
      assert Gettext.gettext(@backend, "Submit") == "Надіслати"

      assert Gettext.gettext(@backend, "Form submitted successfully!") ==
               "Форму успішно надіслано!"

      assert Gettext.gettext(@backend, "Entities") == "Сутності"

      assert Gettext.gettext(@backend, "Status updated to %{status}", status: "x") ==
               "Статус змінено на «x»"

      for {count, expected} <- [{1, "1 запис"}, {3, "3 записи"}, {5, "5 записів"}] do
        assert Gettext.ngettext(@backend, "%{count} record", "%{count} records", count) ==
                 expected
      end
    end)
  end

  test "uk is a known locale of the backend" do
    assert "uk" in Gettext.known_locales(@backend)
  end
end
