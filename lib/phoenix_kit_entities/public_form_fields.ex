defmodule PhoenixKitEntities.PublicFormFields do
  @moduledoc """
  Which fields a public form submission can fill, and which required fields
  it cannot.

  A public submission is validated by the same changeset as an admin save,
  so every field marked required must have a value. A required field the
  public form does not offer (not selected for the form, or of a type that
  never takes a public value) makes every submission fail:
  `unreachable_required/1` names those, for the entity form's warning and
  for the controller's configuration-error answer.
  """

  alias PhoenixKitEntities.FieldTypes

  @doc "The fields a public submission may fill, by key."
  @spec public_fields(map()) :: %{optional(String.t()) => map()}
  def public_fields(%{} = entity) do
    allowed = Map.get(entity.settings || %{}, "public_form_fields", [])
    no_value_types = FieldTypes.no_public_value_types()

    for %{"key" => key, "type" => type} = field <- entity.fields_definition || [],
        key in allowed,
        type not in no_value_types,
        into: %{},
        do: {key, field}
  end

  @doc """
  Required fields (definitions) that the public form cannot fill, in
  definition order.
  """
  @spec unreachable_required(map()) :: [map()]
  def unreachable_required(%{} = entity) do
    public = public_fields(entity)

    Enum.filter(entity.fields_definition || [], fn field ->
      required?(field) and not Map.has_key?(public, field["key"])
    end)
  end

  @doc "Required public fields the submitted `data` leaves blank."
  @spec missing_required(%{optional(String.t()) => map()}, map()) :: [map()]
  def missing_required(public_fields, data) do
    for {key, field} <- public_fields,
        required?(field),
        blank?(Map.get(data, key)),
        do: field
  end

  # `[""]` is what a checkbox group nobody ticked posts (its hidden input).
  defp blank?(values) when is_list(values), do: Enum.all?(values, &(&1 in [nil, ""]))
  defp blank?(value), do: value in [nil, ""]

  # Mirrors `EntityData`'s changeset: any truthy "required", headings exempt.
  defp required?(%{"type" => "heading"}), do: false
  defp required?(field), do: field["required"] not in [nil, false]
end
