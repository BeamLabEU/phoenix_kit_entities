defmodule PhoenixKitEntities.Web.ProjectDataLive do
  @moduledoc """
  The entities **Data** tab for the `phoenix_kit_projects` hub — this
  module's `phoenix_kit_project_extensions/0` contribution (see that
  function in `PhoenixKitEntities`).

  Rendered by the projects hub via `live_render` with the hub's
  embed-session contract: `"project_uuid"`, `"config"` (`entity_uuid`
  links ONE entity to the project), `"current_user_uuid"` / `"locale"`.
  Linkage is CONFIG-based — no FK, no dependency on the projects package;
  the admin pastes the entity uuid in the project's Modules panel (the
  unconfigured state lists the candidates to copy from).

  Read-only: records list with status/date + link-outs to the entities
  admin (records are name-routed — `/admin/entities/<name>/data/...`).
  Off-router-mountable: no `handle_params/3` (the hub's hard requirement).
  """

  use Phoenix.LiveView
  use Gettext, backend: PhoenixKitEntities.Gettext

  import PhoenixKitWeb.Components.Core.Badge, only: [status_badge: 1]

  alias PhoenixKit.Modules.Languages.DialectMapper
  alias PhoenixKit.Settings
  alias PhoenixKit.Utils.Date, as: UtilsDate
  alias PhoenixKit.Utils.Routes
  alias PhoenixKitEntities.EntityData

  @records_limit 50

  @impl true
  def mount(_params, session, socket) do
    locale = session_locale(session)

    # The connected LiveView is a fresh process. The static render runs in the
    # host page's process, which keeps whatever locale it has: never write there.
    if connected?(socket), do: put_locale(locale)

    # Names and titles in the page's language too, as the admin pages read
    # them (`lang: nil` is the primary language).
    lang = [lang: locale]
    entity_uuid = get_in(session, ["config", "entity_uuid"])
    entity = entity_uuid && safe(fn -> PhoenixKitEntities.get_entity(entity_uuid, lang) end)

    {records, total} = if entity, do: load_records(entity.uuid, lang), else: {[], 0}

    candidates =
      if entity,
        do: [],
        else: safe(fn -> PhoenixKitEntities.list_active_entities(lang) end) || []

    {:ok,
     assign(socket,
       # The links name the language themselves: `Routes.path/1` reads it from
       # core's Gettext backend, which the connected process never had set.
       locale: locale,
       project_uuid: session["project_uuid"],
       entity: entity,
       records: records,
       total: total,
       candidates: candidates,
       # Read once here: `format_date_with_user_format/1` queries the setting
       # on every call, which is one query per row.
       date_settings: date_settings()
     )}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="flex flex-col gap-4">
      <%= if @entity do %>
        <div class="flex items-center gap-3">
          <span class={"#{@entity.icon || "hero-cube-transparent"} w-5 h-5 opacity-70"}></span>
          <div class="min-w-0 grow">
            <h3 class="font-semibold truncate">{@entity.display_name_plural || @entity.display_name}</h3>
            <p class="text-xs opacity-60">{records_label(@total)}</p>
          </div>
          <.link
            navigate={Routes.path("/admin/entities/#{@entity.name}/data/new", locale: @locale)}
            class="btn btn-primary btn-sm gap-1"
          >
            {gettext("New record")}
          </.link>
          <.link
            navigate={Routes.path("/admin/entities/#{@entity.name}/data", locale: @locale)}
            class="btn btn-ghost btn-sm gap-1"
          >
            {gettext("Open in Entities")}
          </.link>
        </div>

        <%= if @records == [] do %>
          <div class="card border border-dashed border-base-300 bg-base-100">
            <div class="card-body items-center text-center py-8">
              <p class="text-sm opacity-70">{gettext("No records yet.")}</p>
            </div>
          </div>
        <% else %>
          <div class="overflow-x-auto rounded-lg border border-base-200">
            <table class="table table-sm">
              <thead>
                <tr>
                  <th>{gettext("Title")}</th>
                  <th>{gettext("Status")}</th>
                  <th>{gettext("Updated")}</th>
                </tr>
              </thead>
              <tbody>
                <tr :for={record <- @records} class="hover:bg-base-200/40">
                  <td class="max-w-64">
                    <.link
                      navigate={
                        Routes.path("/admin/entities/#{@entity.name}/data/#{record.uuid}",
                          locale: @locale
                        )
                      }
                      class="link link-hover font-medium truncate block"
                    >
                      {record.title}
                    </.link>
                  </td>
                  <td>
                    <.status_badge
                      status={record.status}
                      label={PhoenixKitEntities.Web.DataNavigator.status_label(record.status)}
                      color={status_class(record.status)}
                    />
                  </td>
                  <td class="text-xs opacity-60 whitespace-nowrap">
                    {format_date(record.date_updated, @date_settings)}
                  </td>
                </tr>
              </tbody>
            </table>
          </div>
          <p :if={@total > length(@records)} class="text-xs opacity-50">
            {gettext("Showing %{shown} of %{total} — the full list lives in the Entities admin.",
              shown: length(@records),
              total: @total
            )}
          </p>
        <% end %>
      <% else %>
        <div class="card border border-dashed border-base-300 bg-base-100">
          <div class="card-body py-6 gap-2">
            <p class="text-sm opacity-70 text-center">
              {gettext("No entity linked to this project yet.")}
            </p>
            <p class="text-xs opacity-50 text-center">
              {gettext(
                "Paste an entity UUID into this tab's settings in the project's Modules & features panel."
              )}
            </p>
            <div :if={@candidates != []} class="mt-2">
              <p class="text-xs font-semibold opacity-60 mb-1">{gettext("Available entities:")}</p>
              <div class="flex flex-col gap-1">
                <div
                  :for={candidate <- @candidates}
                  class="flex items-baseline gap-2 text-xs bg-base-200/60 rounded px-2 py-1"
                >
                  <span class="font-medium shrink-0">{candidate.display_name}</span>
                  <code class="opacity-60 truncate">{candidate.uuid}</code>
                </div>
              </div>
            </div>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  defp records_label(0), do: gettext("No records")
  defp records_label(n), do: ngettext("%{count} record", "%{count} records", n)

  defp status_class("published"), do: "badge-success"
  defp status_class("draft"), do: "badge-ghost"
  defp status_class("archived"), do: "badge-warning"
  defp status_class(_), do: "badge-ghost"

  # Only the rows the tab shows are loaded; the total is counted in SQL, and
  # only when the limit may have cut the list short.
  defp load_records(entity_uuid, lang) do
    opts = [limit: @records_limit] ++ lang
    records = safe(fn -> EntityData.list_by_entity(entity_uuid, opts) end) || []
    shown = length(records)

    if shown < @records_limit do
      {records, shown}
    else
      {records, safe(fn -> EntityData.count_by_entity(entity_uuid) end) || shown}
    end
  end

  # The hub embeds this LiveView in its own process, which starts with no
  # locale, and passes the page's language (a dialect or a base code) in the
  # session. A process that already has a locale keeps it.
  defp put_locale(locale) when is_binary(locale) do
    if process_locale?() do
      :ok
    else
      Gettext.put_locale(PhoenixKitEntities.Gettext, DialectMapper.extract_base(locale))
    end
  end

  defp put_locale(nil), do: :ok

  defp session_locale(%{"locale" => locale}) when is_binary(locale) and locale != "", do: locale
  defp session_locale(_session), do: nil

  # The keys this module's translations read a process's locale from: its own
  # backend's, then the global one. Another backend's locale (core's, say) is
  # never used for them, so it does not count.
  defp process_locale?,
    do: Enum.any?([PhoenixKitEntities.Gettext, Gettext], &Process.get/1)

  # The zone goes in too: without it the date is the UTC one, not the site's.
  defp date_settings do
    ["date_format"]
    |> Settings.get_settings_cached(%{"date_format" => "Y-m-d"})
    |> Map.put("time_zone", UtilsDate.site_time_zone())
  end

  defp format_date(nil, _settings), do: "—"

  defp format_date(date, settings),
    do: UtilsDate.format_date_with_cached_settings(date, settings)

  # An entities DB hiccup degrades the tab to its empty state — a
  # contributed extension tab must never crash the host project page.
  defp safe(fun) do
    fun.()
  rescue
    _ -> nil
  catch
    :exit, _ -> nil
  end
end
