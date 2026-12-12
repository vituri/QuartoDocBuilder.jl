# Configuration system for QuartoDocBuilder.jl
# Provides type-safe configuration with TOML file support

using TOML

"""
Configuration for a reference section group.

# Fields
- `title::String`: Section title displayed in the reference page
- `desc::String`: Optional description below the title
- `subtitle::String`: Optional subtitle for subsections
- `contents::Vector{Any}`: List of function names, symbols, or selector functions
"""
Base.@kwdef struct ReferenceGroup
    title::String
    desc::String = ""
    subtitle::String = ""
    contents::Vector{Any} = Any[]
end

"""
Configuration for navbar items.

# Fields
- `text::String`: Display text for the menu item
- `href::String`: Link URL (empty for dropdown parents)
- `icon::String`: Bootstrap icon name (e.g., "github", "sun")
- `menu::Vector{NavbarItem}`: Nested items for dropdowns
"""
Base.@kwdef mutable struct NavbarItem
    text::String = ""
    href::String = ""
    icon::String = ""
    menu::Vector{NavbarItem} = NavbarItem[]
end

"""
Configuration for a navbar section (supports multiple dropdowns).

Each section can have its own directory of .qmd files that appear as a dropdown
in the navbar and as a sidebar when browsing that section.

# Fields
- `title::String`: Display title in navbar (required)
- `dir::String`: Directory containing .qmd files for this section
- `desc::String`: Description for the section index page
- `dropdown::Bool`: Whether to show as dropdown menu (default: true)
- `dropdown_limit::Int`: Max items before falling back to index link (default: 15)
- `index_file::String`: Path relative to `docs/` (defaults to `{dir}.qmd`). Choose an article in the section to start there without a separate overview.
- `sidebar::Bool`: Whether to show sidebar when in this section (default: true)
- `order::Int`: Order in navbar (lower = more left, default: 100)

# Example
```julia
sections = [
    SectionConfig(title="Tutorials", dir="tutorials", order=1),
    SectionConfig(title="Explanation", dir="explanation", order=2),
    SectionConfig(title="How-to Guides", dir="how-to", order=3, dropdown_limit=20)
]
```
"""
Base.@kwdef struct SectionConfig
    title::String
    dir::String = ""
    desc::String = ""
    dropdown::Bool = true
    dropdown_limit::Int = 15
    index_file::String = ""
    sidebar::Bool = true
    order::Int = 100
end

"""
Configuration for page footer.

# Fields
- `left::String`: Left section content (markdown supported)
- `center::String`: Center section content
- `right::String`: Right section content
"""
Base.@kwdef struct FooterConfig
    left::String = ""
    center::String = ""
    right::String = ""
end

"""
Configuration for multi-version documentation.

When enabled, documentation is deployed to versioned paths (e.g., `/stable/`, `/dev/`, `/v1.0.0/`)
with a dropdown selector to switch between versions.

# Fields
- `enabled::Bool`: Enable versioned documentation (default: false)
- `current::String`: Current version being built (auto-detected from Project.toml if empty)
- `dev_url::String`: URL segment for development docs (default: "dev")
- `stable_url::String`: URL segment for stable release (default: "stable")
- `versions::Vector{String}`: List of versions to show in selector (empty = auto-detect)
- `keep_versions::Int`: Number of older versions to keep (default: 5, 0 = all)
- `dev_branch::String`: Branch that triggers "dev" deployment (default: "main")

# Example
```julia
config = QuartoConfig(
    module_name = MyPackage,
    version = VersionConfig(
        enabled = true,
        dev_branch = "main",
        keep_versions = 5
    )
)
```

# URL Structure
When enabled, documentation is deployed as:
- `/stable/` - Symlink to latest release
- `/dev/` - Development branch documentation
- `/v1.0.0/` - Specific version documentation
- `versions.json` - Manifest of all available versions
"""
Base.@kwdef struct VersionConfig
    enabled::Bool = false
    current::String = ""
    dev_url::String = "dev"
    stable_url::String = "stable"
    versions::Vector{String} = String[]
    keep_versions::Int = 5
    dev_branch::String = "main"
end

"""
Configuration for theming and appearance.

# Fields
- `bootswatch::String`: Bootswatch theme name (default: "" = use default styles)
- `dark_mode::Bool`: Enable light/dark mode toggle (default: true)
- `primary::String`: Primary color (CSS color value)
- `bg::String`: Background color
- `fg::String`: Foreground/text color
- `accent::String`: Accent/link color
- `font_base::String`: Base font family
- `font_heading::String`: Heading font family
- `font_code::String`: Code font family
- `code_highlight::String`: Syntax highlighting theme (default: "github")
- `custom_css::String`: Additional CSS to include
- `custom_scss::String`: Additional SCSS variables
- `use_default_styles::Bool`: Apply default QuartoDocBuilder CSS (default: true)

# Notes
When `bootswatch` is empty (default), the default QuartoDocBuilder styles are applied.
When any bootswatch theme is specified (e.g., "flatly", "cosmo"), the default styles are NOT applied.
"""
Base.@kwdef struct ThemeConfig
    bootswatch::String = ""
    dark_mode::Bool = true
    primary::String = ""
    bg::String = ""
    fg::String = ""
    accent::String = ""
    font_base::String = ""
    font_heading::String = ""
    font_code::String = ""
    code_highlight::String = "github"
    custom_css::String = ""
    custom_scss::String = ""
    use_default_styles::Bool = true
end

"""
    HomeLink(title, href, description)

A shortcut below the homepage introduction. Use a path relative to `docs/`
or an absolute URL. The title and description accept inline Markdown.
"""
struct HomeLink
    title::String
    href::String
    description::String
end

"""
    HomeConfig(; headline="", preview="", links=HomeLink[], body="")

Customize the generated homepage. A plain-text `headline` replaces the visible
site name. Set `preview` and `body` to Quarto include files relative to `docs/`
to replace the illustration and README respectively. Prefix include filenames
with an underscore so Quarto skips them as standalone pages. References in
includes are relative to `docs/index.qmd`. Keep any field empty for its default.

```julia
HomeConfig(headline="Explore signals in Julia", preview="_plot.qmd",
           links=[HomeLink("Examples", "examples.qmd", "Plot your first signal.")])
```
"""
Base.@kwdef struct HomeConfig
    headline::String = ""
    preview::String = ""
    links::Vector{HomeLink} = HomeLink[]
    body::String = ""
end

"""
Main configuration struct for QuartoDocBuilder.

# Fields
## Basic
- `module_name::Union{Module, Nothing}`: The module to document
- `output_dir::String`: Output directory for rendered site (default: "site")
- `repo::String`: GitHub repository in "user/repo" format

- `sitename`, `description`, `logo`, `site_url`: Website title, summary, navbar image and public URL
- `quarto`: Native Quarto options, as nested dictionaries with string keys.
  Mappings merge recursively. Lists and scalar options replace their defaults.

## Execution
- `freeze::String`: Quarto freeze option (default: "auto")
- `cache::String`: Quarto cache option (default: "true")
- `warning::String`: Show warnings (default: "false")

## Reference
- `exports_only::Bool`: Limit pages, navigation and inventory to exported names (default `false`)
- `reference::Vector{ReferenceGroup}`: Reference page organization

## Sections (Multiple Navbar Dropdowns)
- `sections::Vector{SectionConfig}`: Multiple navbar sections with dropdowns
- `home`: Optional `HomeConfig` for a custom headline, live preview, shortcuts and page body
- `get_started::String`: Path to "Get Started" page (shown prominently in navbar)

## News
- `news::Bool`: Generate news page from NEWS.md (default: true)
- `news_file::String`: Path to news file (default: "NEWS.md")

## Navigation
- `pages`: Manual sidebar, e.g. `["intro.qmd", "Guides" => ["first.md", "second.md"]]`.
  Quarto pages live under `docs/`. Markdown imports are read from `docs/src/`.
- `navbar_left::Vector{NavbarItem}`: Custom left navbar items
- `navbar_right::Vector{NavbarItem}`: Custom right navbar items

## Comments
- `comments::Bool`: Enable Giscus comments (default: true)
- `giscus_repo::String`: Repository for Giscus (defaults to `repo`)

## Appearance
- `theme::ThemeConfig`: Theme configuration

## Footer
- `footer::FooterConfig`: Footer configuration

## Versioning
- `version::VersionConfig`: Multi-version documentation configuration

## Build behaviour
- `checkdocs`: Set `:exports` to check exported symbols for missing docstrings.
  Warns by default and fails under `strict=true`. Use `:none` to skip (default).
- `doctest`: Optional `Documenter.doctest` function, run on package docstrings before generation.
- `autolink::Bool`: Automatically convert backtick references to hyperlinks in generated .qmd files (default: true)
- `strict::Bool`: Treat broken internal links as build errors instead of warnings (default: false)
- `include_submodules::Bool`: Recurse into submodules when collecting documented objects, generating
  a page (and inventory entry) for each documented binding in nested modules (default: false)

# Example (with multiple sections)

```julia
config = QuartoConfig(
    module_name = MyPackage,
    repo = "user/MyPackage.jl",
    reference = [
        ReferenceGroup(title="Core", contents=[:main_func, :helper_func]),
        ReferenceGroup(title="Utils", contents=[starts_with("util_")])
    ],
    sections = [
        SectionConfig(title="Tutorials", dir="tutorials", order=1),
        SectionConfig(title="Explanation", dir="explanation", order=2),
        SectionConfig(title="How-to Guides", dir="how-to", order=3)
    ],
    theme = ThemeConfig(bootswatch="cosmo", dark_mode=true)
)
```
"""
Base.@kwdef struct QuartoConfig
    # Basic
    module_name::Union{Module, Nothing} = nothing
    output_dir::String = "site"
    repo::String = ""

    sitename::String = ""
    description::String = ""
    logo::String = ""
    site_url::String = ""
    home::Union{Nothing,HomeConfig} = nothing
    quarto::Dict{String,Any} = Dict{String,Any}()

    # Execution
    freeze::String = "auto"
    cache::String = "true"
    warning::String = "false"

    # Reference
    exports_only::Bool = false
    reference::Vector{ReferenceGroup} = ReferenceGroup[]

    # Sections (multiple navbar dropdowns)
    sections::Vector{SectionConfig} = SectionConfig[]
    get_started::String = ""

    # News
    news::Bool = true
    news_file::String = "NEWS.md"

    # Navigation
    pages::Vector{Any} = Any[]
    navbar_left::Vector{NavbarItem} = NavbarItem[]
    navbar_right::Vector{NavbarItem} = NavbarItem[]

    # Comments
    comments::Bool = true
    giscus_repo::String = ""

    # Appearance
    theme::ThemeConfig = ThemeConfig()

    # Footer
    footer::FooterConfig = FooterConfig()

    # Versioning
    version::VersionConfig = VersionConfig()

    # Build behaviour
    checkdocs::Symbol = :none
    doctest::Union{Function,Nothing} = nothing
    autolink::Bool = true
    strict::Bool = false
    include_submodules::Bool = false
end

function _is_default_theme(theme::ThemeConfig)
    theme.bootswatch == "" &&
    theme.dark_mode == true &&
    theme.primary == "" &&
    theme.bg == "" &&
    theme.fg == "" &&
    theme.accent == "" &&
    theme.font_base == "" &&
    theme.font_heading == "" &&
    theme.font_code == "" &&
    theme.code_highlight == "github" &&
    theme.custom_css == "" &&
    theme.custom_scss == "" &&
    theme.use_default_styles == true
end

function _is_default_footer(footer::FooterConfig)
    footer.left == "" && footer.center == "" && footer.right == ""
end

function _is_default_version(version::VersionConfig)
    version.enabled == false &&
    version.current == "" &&
    version.dev_url == "dev" &&
    version.stable_url == "stable" &&
    isempty(version.versions) &&
    version.keep_versions == 5 &&
    version.dev_branch == "main"
end

function _merge_theme_config(base::ThemeConfig, overrides::ThemeConfig)
    if _is_default_theme(overrides)
        return base
    end

    ThemeConfig(
        bootswatch = !isempty(overrides.bootswatch) ? overrides.bootswatch : base.bootswatch,
        dark_mode = overrides.dark_mode != true ? overrides.dark_mode : base.dark_mode,
        primary = !isempty(overrides.primary) ? overrides.primary : base.primary,
        bg = !isempty(overrides.bg) ? overrides.bg : base.bg,
        fg = !isempty(overrides.fg) ? overrides.fg : base.fg,
        accent = !isempty(overrides.accent) ? overrides.accent : base.accent,
        font_base = !isempty(overrides.font_base) ? overrides.font_base : base.font_base,
        font_heading = !isempty(overrides.font_heading) ? overrides.font_heading : base.font_heading,
        font_code = !isempty(overrides.font_code) ? overrides.font_code : base.font_code,
        code_highlight = overrides.code_highlight != "github" ? overrides.code_highlight : base.code_highlight,
        custom_css = !isempty(overrides.custom_css) ? overrides.custom_css : base.custom_css,
        custom_scss = !isempty(overrides.custom_scss) ? overrides.custom_scss : base.custom_scss,
        use_default_styles = overrides.use_default_styles != true ? overrides.use_default_styles : base.use_default_styles
    )
end

function _merge_footer_config(base::FooterConfig, overrides::FooterConfig)
    if _is_default_footer(overrides)
        return base
    end

    FooterConfig(
        left = !isempty(overrides.left) ? overrides.left : base.left,
        center = !isempty(overrides.center) ? overrides.center : base.center,
        right = !isempty(overrides.right) ? overrides.right : base.right
    )
end

function _merge_version_config(base::VersionConfig, overrides::VersionConfig)
    if _is_default_version(overrides)
        return base
    end

    VersionConfig(
        enabled = overrides.enabled != false ? overrides.enabled : base.enabled,
        current = !isempty(overrides.current) ? overrides.current : base.current,
        dev_url = overrides.dev_url != "dev" ? overrides.dev_url : base.dev_url,
        stable_url = overrides.stable_url != "stable" ? overrides.stable_url : base.stable_url,
        versions = !isempty(overrides.versions) ? overrides.versions : base.versions,
        keep_versions = overrides.keep_versions != 5 ? overrides.keep_versions : base.keep_versions,
        dev_branch = overrides.dev_branch != "main" ? overrides.dev_branch : base.dev_branch
    )
end

# Theme pairing for light/dark modes
const DARK_THEME_MAP = Dict{String, String}(
    "flatly" => "darkly",
    "cosmo" => "cyborg",
    "journal" => "slate",
    "litera" => "superhero",
    "lumen" => "solar",
    "minty" => "vapor",
    "pulse" => "quartz",
    "sandstone" => "slate",
    "simplex" => "superhero",
    "sketchy" => "slate",
    "spacelab" => "cyborg",
    "united" => "slate",
    "yeti" => "slate",
    "zephyr" => "vapor",
    "cerulean" => "cyborg",
    "lux" => "superhero",
    "materia" => "slate",
    "morph" => "vapor"
)

"""
    get_dark_theme(light_theme::String) -> String

Get the corresponding dark theme for a light Bootswatch theme.
"""
function get_dark_theme(light_theme::String)
    get(DARK_THEME_MAP, lowercase(light_theme), "darkly")
end

"""
    detect_repo() -> String

Try to detect the GitHub repository from git remote.
Returns empty string if not found.
"""
function detect_repo()
    try
        remote = read(pipeline(`git remote get-url origin`, stderr=devnull), String)
        m = match(r"github\.com[:/](.+/.+?)(?:\.git)?$", strip(remote))
        return m !== nothing ? m.captures[1] : ""
    catch
        return ""
    end
end

"""
    detect_version() -> String

Detect the current package version from Project.toml.
Searches in current directory and parent directory.
Returns empty string if not found.
"""
function detect_version()
    for path in ["Project.toml", "../Project.toml"]
        if isfile(path)
            try
                toml = TOML.parsefile(path)
                return get(toml, "version", "")
            catch
                continue
            end
        end
    end
    return ""
end

"""
    is_release_tag() -> Bool

Check if current git state is a release tag (v*.*.*)
"""
function is_release_tag()
    try
        tag = strip(read(pipeline(`git describe --exact-match --tags HEAD`, stderr=devnull), String))
        return occursin(r"^v\d+\.\d+\.\d+", tag)
    catch
        return false
    end
end

"""
    get_current_tag() -> String

Get the current git tag if on a tagged commit.
Returns empty string if not on a tag.
"""
function get_current_tag()
    try
        return strip(read(pipeline(`git describe --exact-match --tags HEAD`, stderr=devnull), String))
    catch
        return ""
    end
end

"""
    get_current_branch() -> String

Get the current git branch name.
Returns empty string if not in a git repository.
"""
function get_current_branch()
    try
        return strip(read(pipeline(`git rev-parse --abbrev-ref HEAD`, stderr=devnull), String))
    catch
        return ""
    end
end

"""
    determine_version_segment(config::VersionConfig) -> String

Determine the version segment for the URL path based on git state.
Returns "dev", "vX.Y.Z", or "stable" depending on context.
"""
function determine_version_segment(vc::VersionConfig)
    # If current is explicitly set, use it
    if !isempty(vc.current)
        return vc.current
    end

    # Check if we're on a release tag
    if is_release_tag()
        tag = get_current_tag()
        return tag  # e.g., "v1.0.0"
    end

    # Check if we're on the dev branch
    branch = get_current_branch()
    if branch == vc.dev_branch
        return vc.dev_url  # e.g., "dev"
    end

    # Fallback: use version from Project.toml or dev
    version = detect_version()
    return !isempty(version) ? "v$version" : vc.dev_url
end

"""
    default_config(module_name::Module) -> QuartoConfig

Generate a configuration with sensible defaults for a module.
Attempts to auto-detect repository from git remote.

# Arguments
- `module_name::Module`: The module to document

# Example
```julia
config = default_config(MyPackage)
```
"""
function default_config(module_name::Module)
    repo = detect_repo()
    QuartoConfig(
        module_name = module_name,
        repo = repo,
        giscus_repo = repo
    )
end

"""
    load_config(path::String="_quartodoc.toml") -> Union{QuartoConfig, Nothing}

Load configuration from a TOML file.
Returns `nothing` if the file doesn't exist.

# Arguments
- `path::String`: Path to the TOML configuration file

# Example
```julia
config = load_config("_quartodoc.toml")
if config !== nothing
    quarto_build_site(config)
end
```
"""
function load_config(path::String="_quartodoc.toml")
    if !isfile(path)
        return nothing
    end

    data = TOML.parsefile(path)
    _toml_to_config(data)
end

"""
    _toml_to_config(data::Dict) -> QuartoConfig

Internal function to convert TOML data to QuartoConfig.
"""
function _toml_to_config(data::Dict)
    # Parse project section
    project = get(data, "project", Dict())

    h = get(data, "home", nothing)
    home = h === nothing ? nothing : HomeConfig(
        headline=get(h, "headline", ""), preview=get(h, "preview", ""),
        body=get(h, "body", ""),
        links=[HomeLink(link["title"], link["href"], get(link, "description", ""))
               for link in get(h, "links", [])]
    )

    # Parse execution section
    execution = get(data, "execution", Dict())

    # Parse reference groups
    reference_data = get(data, "reference", [])
    reference = ReferenceGroup[]
    for group in reference_data
        push!(reference, ReferenceGroup(
            title = get(group, "title", ""),
            desc = get(group, "desc", ""),
            subtitle = get(group, "subtitle", ""),
            contents = get(group, "contents", Any[])
        ))
    end

    # Parse sections (multiple navbar dropdowns)
    sections_data = get(data, "sections", [])
    sections = SectionConfig[]
    for sec in sections_data
        push!(sections, SectionConfig(
            title = get(sec, "title", ""),
            dir = get(sec, "dir", ""),
            desc = get(sec, "desc", ""),
            dropdown = get(sec, "dropdown", true),
            dropdown_limit = get(sec, "dropdown_limit", 15),
            index_file = get(sec, "index_file", ""),
            sidebar = get(sec, "sidebar", true),
            order = get(sec, "order", 100)
        ))
    end

    # Parse theme section
    theme_data = get(data, "theme", Dict())
    theme = ThemeConfig(
        bootswatch = get(theme_data, "bootswatch", ""),
        dark_mode = get(theme_data, "dark_mode", true),
        primary = get(theme_data, "primary", ""),
        bg = get(theme_data, "bg", ""),
        fg = get(theme_data, "fg", ""),
        accent = get(theme_data, "accent", ""),
        font_base = get(theme_data, "font_base", ""),
        font_heading = get(theme_data, "font_heading", ""),
        font_code = get(theme_data, "font_code", ""),
        code_highlight = get(theme_data, "code_highlight", "github"),
        custom_css = get(theme_data, "custom_css", ""),
        custom_scss = get(theme_data, "custom_scss", ""),
        use_default_styles = get(theme_data, "use_default_styles", true)
    )

    # Parse footer section
    footer_data = get(data, "footer", Dict())
    footer = FooterConfig(
        left = get(footer_data, "left", ""),
        center = get(footer_data, "center", ""),
        right = get(footer_data, "right", "")
    )

    # Parse news section
    news_data = get(data, "news", Dict())
    # Parse version section
    version_data = get(data, "version", Dict())
    version = VersionConfig(
        enabled = get(version_data, "enabled", false),
        current = get(version_data, "current", ""),
        dev_url = get(version_data, "dev_url", "dev"),
        stable_url = get(version_data, "stable_url", "stable"),
        versions = get(version_data, "versions", String[]),
        keep_versions = get(version_data, "keep_versions", 5),
        dev_branch = get(version_data, "dev_branch", "main")
    )
    # Build config
    repo = get(project, "repo", "")
    QuartoConfig(
        module_name = nothing,  # Will be set when calling quarto_build_site
        output_dir = get(project, "output_dir", "site"),
        repo = repo,
        sitename = get(project, "sitename", ""),
        description = get(project, "description", ""),
        logo = get(project, "logo", ""),
        home = home,
        site_url = get(project, "site_url", ""),
        quarto = get(data, "quarto", Dict()),
        freeze = string(get(execution, "freeze", "auto")),
        cache = string(get(execution, "cache", "true")),
        warning = string(get(execution, "warning", "false")),
        exports_only = get(project, "exports_only", false),
        reference = reference,
        sections = sections,
        pages = get(project, "pages", Any[]),
        get_started = get(project, "get_started", ""),
        news = get(news_data, "enabled", true),
        news_file = get(news_data, "file", "NEWS.md"),
        comments = get(project, "comments", true),
        giscus_repo = get(project, "giscus_repo", repo),
        theme = theme,
        footer = footer,
        version = version,
        checkdocs = Symbol(get(project, "checkdocs", "none")),
        autolink = get(project, "autolink", true),
        strict = get(project, "strict", false),
        include_submodules = get(project, "include_submodules", false)
    )
end

"""
    validate_config(config::QuartoConfig) -> Bool

Validate a configuration struct. Returns true if valid.
Prints warnings for any issues found.

# Arguments
- `config::QuartoConfig`: Configuration to validate
"""
function validate_config(config::QuartoConfig)
    valid = true

    if config.module_name === nothing
        @warn "QuartoConfig: module_name is not set"
        valid = false
    end

    if isempty(config.repo)
        @warn "QuartoConfig: repo is not set. GitHub links and Giscus comments may not work."
    end

    # Validate theme
    valid_themes = ["cerulean", "cosmo", "cyborg", "darkly", "flatly", "journal",
                    "litera", "lumen", "lux", "materia", "minty", "morph", "pulse",
                    "quartz", "sandstone", "simplex", "sketchy", "slate", "solar",
                    "spacelab", "superhero", "united", "vapor", "yeti", "zephyr"]

    if !isempty(config.theme.bootswatch) && !(lowercase(config.theme.bootswatch) in valid_themes)
        @warn "QuartoConfig: Unknown bootswatch theme '$(config.theme.bootswatch)'. Valid themes: $(join(valid_themes, ", "))"
    end

    return valid
end

"""
    merge_config(base::QuartoConfig, overrides::QuartoConfig) -> QuartoConfig

Merge two configurations, with `overrides` taking precedence for any field
that differs from its default constructor value.
Useful for combining file-based config with programmatic options.
"""
function merge_config(base::QuartoConfig, overrides::QuartoConfig)
    QuartoConfig(
        module_name = overrides.module_name !== nothing ? overrides.module_name : base.module_name,
        output_dir = !isempty(overrides.output_dir) && overrides.output_dir != "site" ? overrides.output_dir : base.output_dir,
        repo = !isempty(overrides.repo) ? overrides.repo : base.repo,
        sitename = !isempty(overrides.sitename) ? overrides.sitename : base.sitename,
        description = !isempty(overrides.description) ? overrides.description : base.description,
        logo = !isempty(overrides.logo) ? overrides.logo : base.logo,
        home = overrides.home === nothing ? base.home : overrides.home,
        site_url = !isempty(overrides.site_url) ? overrides.site_url : base.site_url,
        quarto = _merge_options(base.quarto, overrides.quarto),
        freeze = overrides.freeze != "auto" ? overrides.freeze : base.freeze,
        cache = overrides.cache != "true" ? overrides.cache : base.cache,
        warning = overrides.warning != "false" ? overrides.warning : base.warning,
        exports_only = overrides.exports_only || base.exports_only,
        reference = !isempty(overrides.reference) ? overrides.reference : base.reference,
        sections = !isempty(overrides.sections) ? overrides.sections : base.sections,
        pages = isempty(overrides.pages) ? base.pages : overrides.pages,
        get_started = !isempty(overrides.get_started) ? overrides.get_started : base.get_started,
        news = overrides.news != true ? overrides.news : base.news,
        news_file = overrides.news_file != "NEWS.md" ? overrides.news_file : base.news_file,
        navbar_left = !isempty(overrides.navbar_left) ? overrides.navbar_left : base.navbar_left,
        navbar_right = !isempty(overrides.navbar_right) ? overrides.navbar_right : base.navbar_right,
        comments = overrides.comments != true ? overrides.comments : base.comments,
        giscus_repo = !isempty(overrides.giscus_repo) ? overrides.giscus_repo : base.giscus_repo,
        theme = _merge_theme_config(base.theme, overrides.theme),
        footer = _merge_footer_config(base.footer, overrides.footer),
        version = _merge_version_config(base.version, overrides.version),
        checkdocs = overrides.checkdocs == :none ? base.checkdocs : overrides.checkdocs,
        doctest = overrides.doctest === nothing ? base.doctest : overrides.doctest,
        autolink = overrides.autolink != true ? overrides.autolink : base.autolink,
        strict = overrides.strict != false ? overrides.strict : base.strict,
        include_submodules = overrides.include_submodules != false ? overrides.include_submodules : base.include_submodules
    )
end
