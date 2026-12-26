# Design decisions (2026-12-26)

Leftovers from the review rounds of PR #61, settled with the external AI panel.
Panel: codex (GPT-6.3-Astra), grok (Grok 4.7), agy (Gemini 4 Neon, told to use no tools), vibe (Mistral Large 4), kimi (K3.1 Pro). Each seat gave a verdict per item on a brief with file:line context; decisions below follow the arguments, not the vote count. Items marked **Max** are not built: they are data-model, hard-to-undo, money/pricing or visible privacy/security calls.

| # | Question | Decision | Why |
|---|---|---|---|
| EN1 | Descending FieldQuery sort not index-backed | Help text and FieldQuery moduledoc say the index helps filtering and ascending sorts (et/ru) | DESC NULLS FIRST would reorder callers' lists; a second index doubles cost. Built: 397d8d4. |
| EN2 | Required non-public field fails every submission | Entity form builder warns when a required field is outside the effective public set; visitors get a distinct message for missing required fields they can fill, and a configuration-error message otherwise (no internal field names) | Required stays required (codex refinement on the impossible-retry loop). Built: 940365d. |
| EN3 | Public submissions published and in the sitemap | Entity-form checkbox for `sitemap_exclude`, ticked when the public form is first switched on (an earlier choice is kept); docs. **Max**: whether existing public-form entities (key unset) should be excluded by default | Closes the exposure for new and re-saved forms without changing stored status; changing current sitemaps is a visible privacy/SEO call (codex, grok, agy). Built: c481a29. |
| EN4 | Mirror file written non-atomically | Unique temp file in the same directory, then rename; temp removed on failure | No torn JSON; a stale snapshot heals on the next write. Built: 36529f3. |
| EN5 | DataNavigator reloads on any entity's events | Subscribes to the selected entity's topic (switching on change), all-data topic only for the combined view; reloads coalesced; stale messages ignored. Paging + SQL search is a follow-up | Paging collides with drag-reorder and tree order. Built: b1b17de. |
| EN6 | Slug-less records duplicate on import | Export carries the record uuid; import matches uuid within the entity first, then slug; an unused exported uuid is kept on create | Codex: keeping the uuid makes repeated imports into another DB converge too. Built: c168a21. |
| EN7 | Mirror drops parent and position | Position exported and applied (old files without it unchanged); parents documented as not mirrored | Codex: parent resolution needs write ordering and cycle checks (prevalidation reads the parent row). Built: c168a21. |

README documents the public-form and mirror behaviour (938a724). Each built
item has a test that fails against the library as it was before this round
(11 tests; the "uuid taken by another entity" and "failed write" tests pin
behaviour that held before too).

Escalated to Max: EN3's default for existing public-form entities (key unset =
records stay listed in the sitemap).

## Final round (2026-12-26): items escalated to Max, decided with the panel

Max delegated the decision. Panel: all five seats chose (a), exclude by
default; grok and kimi also asked for a visible notice so a site sees why
URLs left its sitemap.

| # | Question | Decision | Why | Built |
|---|---|---|---|---|
| EN3 | Existing public-form entities (no `sitemap_exclude` key) still listed in the sitemap | One predicate, `PhoenixKitEntities.sitemap_excluded?/1`, used by the sitemap source, the entity form checkbox and its toggle: a saved `true` leaves the entity out, a saved `false` lists it, and no key leaves it out when the entity has or had a public form (`public_form_enabled`, or the `public_form_fields` list written the first time the form is enabled and kept when it is switched off); any other entity is listed as before. The checkbox shows whenever the entity has or had a form, with the effective value, and a notice explains the default where it applies. README: leaving records out of the sitemap does not hide their URLs | Submissions are stored `published`, so visitor data was indexable (all seats). A form switched off keeps its published submissions (agy, kimi, vibe). Showing the effective value keeps the first click on an implicitly ticked box from writing `true` and looking ineffective (codex). The notice tells testimonial/listing sites why URLs left (grok, kimi). Not a delete: no record changes, reversible by unticking | ca545e4 |
