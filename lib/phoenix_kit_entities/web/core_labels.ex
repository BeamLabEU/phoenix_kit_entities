defmodule PhoenixKitEntities.Web.CoreLabels do
  @moduledoc false

  alias PhoenixKitWeb.Components.MultilangForm

  @doc """
  Attributes that ask core's `<.translatable_field>` to wrap a long caption
  instead of letting it leave its card.

  Empty on a core whose component has no `wrap_label` yet: the component takes
  global attributes, so an assign it does not declare would end up on the
  `<input>` itself. Asked at call time, so a core update needs no rebuild of
  this module.
  """
  def wrap_label do
    if wraps?(), do: %{wrap_label: true}, else: %{}
  end

  @doc """
  Whether the installed core's `<.translatable_field>` has `wrap_label`.

  `false` when core no longer says, so that a later core can only cost the
  wrapping and never the form.
  """
  def wraps?(module \\ MultilangForm) do
    Code.ensure_loaded?(module) and function_exported?(module, :__components__, 0) and
      module.__components__()
      |> Map.get(:translatable_field, %{})
      |> Map.get(:attrs, [])
      |> Enum.any?(&(&1.name == :wrap_label))
  end
end
