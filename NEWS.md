# QuartoDocBuilder 0.5.0 (2026-12-12)

## Building a site

- Build a project directly from a module with `quarto_build_site(MyPackage; render=true)`. The builder discovers guide directories and the getting-started page. Omit `render=true` to run Quarto separately.
- Use `HomeConfig` and `HomeLink` to add a headline, a Quarto preview, shortcuts and a custom page body. An existing hand-edited `docs/index.qmd` stays intact.
- Configure native Quarto options through the `quarto` dictionary in Julia or the `[quarto]` tables in TOML. This includes search, branding, code annotations and layout.
- The default theme now includes responsive navigation, light and dark palettes, keyboard search, reader mode and styled tabsets.

## API and manuals

- Filter the API index by name, group or description. Jump between groups using the table of contents on desktop or a compact picker on mobile. Each binding page includes its signatures and links to source when available.
- Set `exports_only=true` to restrict the generated API and inventory to documented exports. Set `checkdocs=:exports` with `strict=true` to fail on undocumented exports.
- Order guides with `pages` and mix native Quarto pages with selected Documenter Markdown files. The importer supports `@docs`, module lists in `@autodocs`, `@ref`, `@index`, `@contents` and unnamed example and setup blocks.
- Pass `doctest=Documenter.doctest` to check package docstrings before generating the site. This optional hook leaves manual doctests to Documenter.

## Fixes

- The changelog preserves inline code such as `@docs` and existing Markdown links when turning GitHub references into links.

## Upgrading from 0.4

- Existing keyword-based `QuartoConfig` builds remain supported. Code that constructs `QuartoConfig` positionally must account for the new fields. The build now returns the absolute path to the generated project or rendered site.
- Keep persistent changes to `docs/_quarto.yml` in the build configuration. Back up and move an older `docs/index.qmd` before rebuilding if you want to adopt the new generated homepage.
- Julia 1.6 remains supported. Rendering HTML requires the Quarto CLI. Review imported executable examples before rendering them.

# QuartoDocBuilder 0.4.0 (2026-06-11)

## New Features

- **Automatic cross-reference autolinking**: backticked mentions like `` `my_function` `` in docstrings now become links to the corresponding reference pages during `quarto_build_site`. Controlled by the new `QuartoConfig` field `autolink` (default `true`). Links inside code blocks and existing links are never touched.
- **Strict mode**: new `QuartoConfig` field `strict` (default `false`). After building, all internal links are validated; with `strict = true` the build fails listing every broken link (like Documenter.jl), otherwise a warning is emitted.
- **Inventory-based external cross-references**: external package links are now resolved through Sphinx `objects.inv` inventories (the format Documenter.jl publishes) instead of guessed URLs. `register_external_docs` loads inventories automatically; unresolvable references are left unlinked instead of producing broken URLs.
- **`objects.inv` emission**: every built site now ships its own `objects.inv` (via `generate_inventory`/`write_inventory`), so other packages can reliably cross-link to your documentation.
- **Submodule documentation**: new `QuartoConfig` field `include_submodules` (default `false`) documents bindings from nested submodules, with collision-safe page names (`Inner.foo.qmd` when `foo` exists in two modules). A warning now tells you when documented submodules are being skipped.
- New exports: `Inventory`, `InventoryItem`, `load_inventory`, `write_inventory`, `generate_inventory`, `resolve_inventory`, `reference_page_names`.

## Bug Fixes

- Fixed a crash in `quarto_doc_short` (and therefore in `quarto_build_site` with the default ungrouped reference page) for docstrings that start with a paragraph instead of a signature code block.
- Docstring rendering is now structure-agnostic: it walks the Markdown AST generically instead of assuming a fixed shape, so any well-formed docstring renders without errors.
- Admonitions now map to the correct Quarto callout types (`!!! note` → `callout-note`, `!!! tip` → `callout-tip`, `!!! danger` → `callout-important`, ...) instead of always rendering as warnings.
- All docstring headers are demoted consistently (H1→H3, H2→H4, ...), so headings inside docstrings no longer pollute the page table of contents.
- `resolve_external_ref`/`autolink_external` no longer fabricate `/lib/types/#` URLs that 404 on most sites.
- Fixed multi-version deployment end to end. The workflow from `quarto_github_action_versioned` previously generated invalid YAML, published `/stable/` as a symlink (which GitHub Pages does not serve, yielding a 404), and the version-selector dropdown assumed the docs were hosted at a domain root. Now `stable` is a real published copy of the latest release, the version selector locates `versions.json` and switches versions correctly under project-page subpaths (e.g. `user.github.io/Repo.jl/`), and the site root redirects to `dev/` until the first release exists.

## Breaking Changes

- `ExternalDocsRegistry` now stores inventories alongside base URLs (its field layout changed). Code constructing it via the zero-argument constructor is unaffected.
- New dependencies: CodecZlib (zlib for `objects.inv`) and Downloads.

# QuartoDocBuilder 0.2.0 (2026-01-25)

## Breaking Changes

- Removed deprecated kwarg-based API functions (`quarto_yaml`, `quarto_build_site(module; kwargs...)`)
- Removed broken article functions that referenced non-existent `config.articles` field:
  - `quarto_articles_index`
  - `quarto_articles_index_manual`
  - `build_articles_navbar`
  - `build_articles_yaml`
  - `create_articles_directory`

## New Features

- **Optional default styles**: Default QuartoDocBuilder CSS is now only applied when no bootswatch theme is specified
- New `use_default_styles` field in `ThemeConfig` for explicit control over default CSS
- Default styles are bundled in `src/default_styles.css` and automatically applied when:
  - No `bootswatch` theme is set
  - No custom CSS/SCSS is provided
  - `use_default_styles` is `true` (default)

## Bug Fixes

- Fixed code block formatting in docstrings showing raw `{julia}` markers (#fix)
- Fixed browser tab title showing "index" instead of package name on home page

## Improvements

- `quarto_index()` now adds proper YAML front matter with the package name as title
- Cleaner config-based API is now the only supported approach
- Updated module docstring with config-based examples

---

# QuartoDocBuilder 0.1.0 (2026-01-24)

## Features

- Initial release with pkgdown-like functionality for Julia packages
- Configuration system with type-safe `QuartoConfig` struct
- Reference page grouping with pkgdown-style selectors (`starts_with`, `ends_with`, `matches`, `contains`)
- Articles/vignettes system with auto-discovery and navbar dropdowns
- NEWS.md parsing and changelog page generation with GitHub issue linking
- Light/dark mode toggle with automatic theme pairing (flatly/darkly, cosmo/cyborg, etc.)
- Auto-linking of function references in documentation
- GitHub Actions workflow generation for automated deployment
- Giscus comments integration for reader feedback
- Custom theming support (colors, fonts, CSS/SCSS)
- TOML configuration file support (`_quartodoc.toml`)

## Dependencies

- Only uses Julia stdlib packages (Markdown, TOML)
- No external dependencies required
- Minimum Julia version: 1.6
