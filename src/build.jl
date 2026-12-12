function _yaml_escape(value::AbstractString)
    replace(replace(String(value), "\\" => "\\\\"), "\"" => "\\\"")
end

function _ensure_docs_dir()
    mkpath("docs")
end

"""
    quarto_index(; title::String="")

Generate the index.qmd file from README.md with proper YAML front matter.

# Arguments
- `title::String`: Title for the page (shown in browser tab). Defaults to "Home".
"""
function quarto_index(; title::String="")
    _ensure_docs_dir()

    isfile("docs/index.qmd") && return
    page_title = isempty(title) ? "Home" : title
    readme = isfile("README.md") ? read("README.md", String) : "[Reference](reference.qmd)"
    # A README normally starts with the same title as the generated page.
    readme = replace(readme, r"^# [^\n]*\n+" => "")
    write("docs/index.qmd", "---\ntitle: \"$(_yaml_escape(page_title))\"\n---\n\n", readme)
end

# Only refresh our starter if its body still matches what we wrote.
# Any manual change (including removing the comment) takes ownership.
function _write_starter(path, body)
    if isfile(path)
        old = read(path, String)
        parts = match(r"(?s)^(.*)\n<!-- QuartoDocBuilder: ([0-9a-f]{64}) -->\n\z", old)
        parts === nothing && return false
        bytes2hex(sha256(parts[1])) == parts[2] || return false
    end
    write(path, body, "\n<!-- QuartoDocBuilder: $(bytes2hex(sha256(body))) -->\n")
    true
end

function _home_include(path)
    if isabspath(path) || ".." in splitpath(path) || occursin(r"[{}\r\n\"]", path)
        throw(ArgumentError("Expected a homepage include path relative to docs/, got $path"))
    end
    isfile(joinpath("docs", path)) || throw(ArgumentError("Missing homepage include docs/$path"))
    "{{< include \"$path\" >}}"
end

function _home_links(links)
    isempty(links) && return ""
    items = ["::: {.qdb-path}\n\n[$(l.title)]($(l.href))\n\n$(l.description)\n\n:::" for l in links]
    ":::: {.qdb-paths}\n\n" * join(items, "\n\n") * "\n\n::::\n\n"
end

function _homepage(config, catalog)
    home = something(config.home, HomeConfig())
    title = _sitename(config)
    readme = isfile("README.md") ? read("README.md", String) : ""
    readme = replace(readme, r"^# [^\n]*\n+" => "")
    lead = config.description
    if isempty(lead)
        intro = match(r"(?s)^([\p{L}][^\n]*(?:\n[^\n]+)*)(?:\n\n|$)", readme)
        if intro !== nothing && length(intro[1]) <= 360
            lead = String(intro[1])
            readme = replace(readme, intro.match => ""; count=1)
        else
            lead = "Julia package documentation"
        end
    end
    primary = isempty(config.get_started) ? "" :
        "[Get started]($(config.get_started)){.btn .btn-primary}"
    layout = isempty(home.preview) ? "" : " .qdb-showcase"
    shortcuts = _home_links(home.links)
    isempty(shortcuts) || (layout *= " .qdb-with-paths")
    headline = isempty(home.headline) ? title : home.headline
    content = isempty(home.body) ? readme : _home_include(home.body)
    art = !isempty(home.preview) ? _home_include(home.preview) :
        isempty(config.logo) ? "```{=html}\n" * read(joinpath(@__DIR__, "book.svg"), String) * "```" :
        "![]($(config.logo)){.qdb-book}"
    heading = replace(replace(replace(headline, "&"=>"&amp;"), "<"=>"&lt;"), ">"=>"&gt;")
    body = """---
pagetitle: "$(_yaml_escape(title))"
toc: false
page-layout: full
repo-actions: false
---

::::: {.qdb-home}

:::: {.qdb-intro .grid$layout}

::: {.qdb-lead .g-col-12 .g-col-md-8}

```{=html}
<header class="quarto-title-block" id="title-block-header"><h1 class="title">$heading</h1></header>
```

$lead

$primary [API reference](reference.qmd){.btn .btn-outline-primary}

:::

::: {.g-col-12 .g-col-md-4}

$art

:::

::::

$shortcuts$content

:::::
"""
    if _write_starter("docs/index.qmd", _autolink_file_content(body,
            _reference_index(config.module_name, catalog.pages, "reference");
            auto=config.autolink, strict=config.strict, source="README.md"))
        @info "Generated docs/index.qmd"
    end
end

"""
    quarto_git_ignore(output_dir="site")

Add missing Quarto build artifacts to `docs/.gitignore`, retaining user rules.
"""
function quarto_git_ignore(output_dir::String="site")
    _ensure_docs_dir()
    file = "docs/.gitignore"
    current = isfile(file) ? read(file, String) : ""
    missing = setdiff(["$output_dir/", ".quarto/", ".jupyter_cache/", "_freeze/"],
                      split(current, '\n'))
    isempty(missing) && return
    open(file, "a") do io
        isempty(current) || endswith(current, "\n") || println(io)
        println(io, join(missing, "\n"))
    end
end



"""
    _mask_regions(text::String, pattern::Regex) -> (masked::String, store::Vector{String})

Replace all non-overlapping matches of `pattern` in `text` with unique placeholder
tokens of the form `\x00MASK_N\x00`. Returns the masked text and a vector of the
original matched strings (indexed by N, 0-based).
"""
function _mask_regions(text::String, pattern::Regex)
    store = String[]
    result = replace(text, pattern => function(m)
        push!(store, m)
        "\x00MASK_$(length(store) - 1)\x00"
    end)
    result, store
end

"""
    _unmask_regions(text::String, store::Vector{String}) -> String

Restore placeholder tokens inserted by `_mask_regions`.
"""
function _unmask_regions(text::String, store::Vector{String})
    result = text
    for (i, original) in enumerate(store)
        result = replace(result, "\x00MASK_$(i - 1)\x00" => original)
    end
    result
end

"""
    _autolink_file_content(text::String, index::ReferenceIndex; self_name::String="") -> String

Apply `autolink_references` to `text` while:
- Skipping content inside fenced code blocks (``` ... ```).
- Skipping existing markdown links to avoid double-linking.
- Skipping the self-reference entry (the page for `foo` won't link `foo` to itself).
"""
function _autolink_file_content(text::String, index::ReferenceIndex; self_name::String="",
                                auto=true, strict=false, source="")
    local_entries = copy(index.entries)
    if !isempty(self_name) && haskey(local_entries, self_name)
        target = local_entries[self_name]
        filter!(pair -> last(pair) != target, local_entries)
    end
    local_index = ReferenceIndex(local_entries, index.module_name)
    # Use one pass: separate stores would reuse the same placeholder number
    # for both a fenced example and a link and silently corrupt the example.
    protected = r"(?ms)\A---\r?\n.*?^---[ \t]*$|^ {0,3}(`{3,}|~{3,})[^\n]*\n.*?^ {0,3}\1[ \t]*$|!?\[[^\]\n]*\]\([^\n)]*\)|``[^`]*``"
    masked, regions = _mask_regions(text, protected)
    # Explicit Documenter links are meaningful even with implicit links off.
    ref = r"^\[([^\]]+)\]\(@ref(?:\s+([^)]+))?\)$"
    for (i, region) in enumerate(regions)
        m = match(ref, region)
        m === nothing && continue
        label, target = m.captures
        name = strip(target === nothing ? label : target, ['`', ' '])
        url = resolve_reference(String(name), index)
        if url === nothing
            msg = "Unresolved @ref '$name' in $source"
            strict && error(msg)
            @warn msg
            regions[i] = label
        else
            regions[i] = "[$label]($url)"
        end
    end
    _unmask_regions(auto ? autolink_references(masked, local_index) : masked, regions)
end

"""
    _validate_internal_links(docs_dir::String; strict::Bool=false)

Scan all .qmd files under `docs_dir` for relative markdown links to .qmd targets.
Links inside fenced code blocks are ignored (they are examples, not navigation).
If any targets are missing:
- When `strict` is true, throw an error listing every broken link.
- When `strict` is false, emit a single `@warn` summarising them.
"""
function _validate_internal_links(docs_dir::String; strict::Bool=false)
    broken = Tuple{String, String}[]  # (source_file, target_url)

    for (root, _, filenames) in walkdir(docs_dir)
        for fname in filenames
            endswith(fname, ".qmd") || continue
            filepath = joinpath(root, fname)
            file_dir = dirname(filepath)
            content = read(filepath, String)
            content, _ = _mask_regions(content, r"```[\s\S]*?```")
            content, _ = _mask_regions(content, r"``[^`]+``")
            content, _ = _mask_regions(content, r"`[^`\n]+`")

            for m in eachmatch(r"\[([^\]]*)\]\(([^)]+)\)", content)
                url = m.captures[2]

                # Skip external links, mailto, and anchor-only links
                startswith(url, "http://") && continue
                startswith(url, "https://") && continue
                startswith(url, "mailto:") && continue
                startswith(url, "#") && continue

                # Strip fragment and query string
                path = split(url, "#")[1]
                path = split(path, "?")[1]
                isempty(path) && continue

                # Only care about .qmd targets
                endswith(path, ".qmd") || continue

                target = normpath(joinpath(file_dir, path))
                if !isfile(target)
                    push!(broken, (filepath, url))
                end
            end
        end
    end

    if isempty(broken)
        return
    end

    msg_lines = ["Broken internal links found:"]
    for (src, tgt) in broken
        push!(msg_lines, "  $src -> $tgt")
    end
    msg = join(msg_lines, "\n")

    if strict
        error(msg)
    else
        @warn msg
    end
end

"""
    quarto_build_site(mod::Module; root=pwd(), render=false, kwargs...)
    quarto_build_site(config::QuartoConfig; root=pwd(), render=false)

Generate a Quarto project in `root/docs`. Set `render=true` to run the Quarto CLI
and produce HTML in the same call. Returns the absolute project or output path.

With a module, pass any `QuartoConfig` option directly. By default this form
detects the GitHub remote, looks for articles under `tutorials`, `guides`,
`how-to`, `articles` and `explanation`, and leaves comments off. Pass
`sections=SectionConfig[]` to disable discovery. Explicit options take priority.

```julia
quarto_build_site(MyPackage; root=dirname(@__DIR__), strict=true, render=true)
```
"""
function quarto_build_site(mod::Module; root::AbstractString=pwd(), render::Bool=false, kwargs...)
    cd(root) do
        sections = get(kwargs, :sections) do
            [SectionConfig(title=title, dir=dir) for (title, dir) in
                (("Tutorials", "tutorials"), ("Guides", "guides"), ("How-to", "how-to"),
                 ("Articles", "articles"), ("Explanation", "explanation"))
                if !isempty(discover_articles("docs/$dir"))]
        end
        start = ""
        for section in sort(sections; by=s -> s.order)
            candidate = detect_get_started(mod; dir="docs/" * section.dir)
            candidate === nothing && continue
            start = candidate
            break
        end
        config = QuartoConfig(; module_name=mod, repo=detect_repo(), comments=false,
                              sections=sections, get_started=start, kwargs...)
        _build_site(config, render)
    end
end

function quarto_build_site(config::QuartoConfig; root::AbstractString=pwd(), render::Bool=false)
    cd(root) do
        _build_site(config, render)
    end
end

function _check_documentation(config)
    mod = config.module_name
    config.checkdocs in (:none, :exports) || throw(ArgumentError("checkdocs must be :none or :exports"))
    if config.checkdocs == :exports
        modules = Module[mod]
        seen = Set{Module}()
        missing = String[]
        while !isempty(modules)
            current = pop!(modules)
            current in seen && continue
            push!(seen, current)
            for name in check_missing_docstrings(current; warn=false)
                push!(missing, "$(current).$name")
            end
            config.include_submodules || continue
            for name in names(current; all=true)
                isdefined(current, name) || continue
                child = getfield(current, name)
                child isa Module && parentmodule(child) === current && push!(modules, child)
            end
        end
        if !isempty(missing)
            msg = "Missing docstrings for exported symbols: " * join(sort(missing), ", ")
            config.strict && error(msg)
            @warn msg
        end
    end
    if config.doctest !== nothing
        config.doctest(mod; manual=false) === false && error("Doctest failed for $mod")
    end
end

function _build_site(config::QuartoConfig, render::Bool)
    if config.module_name === nothing
        error("QuartoConfig.module_name must be set")
    end

    _check_documentation(config)
    _ensure_docs_dir()

    # Create .gitignore
    quarto_git_ignore(_output_dir(config))

    catalog = _catalog(config)
    _write_reference(config, catalog)
    _write_manual(config, catalog)

    # Create section directories and index files
    for section in config.sections
        section_dir = "docs/" * section.dir
        index_file = !isempty(section.index_file) ? section.index_file : "$(section.dir).qmd"
        index_path = "docs/$index_file"

        # Create directory if it doesn't exist
        if !isdir(section_dir)
            mkpath(section_dir)
        end

        # Create index file if it doesn't exist
        if !isfile(index_path)
            desc = !isempty(section.desc) ? section.desc : "Explore the $(section.title) section."
            mkpath(dirname(index_path))
            write(index_path, """---
title: "$(_yaml_escape(section.title))"
listing:
  - id: $(section.dir)-listing
    contents: "$(section.dir)/*.qmd"
    type: default
---

$desc

::: {#$(section.dir)-listing}
:::
""")
            @info "Created section index: $index_path"
        end
    end

    # Generate news page
    if config.news && isfile(config.news_file)
        quarto_news_page(config)
    end

    quarto_yaml_from_config(config; force=true, catalog=catalog)

    # Seed a customizable landing page
    _homepage(config, catalog)

    # Generate styles
    quarto_styles_from_config(config)
    # Generate version selector assets if versioning is enabled
    if config.version.enabled
        write_version_selector_assets("docs")

        # Determine current version for info
        version_segment = determine_version_segment(config.version)
        @info "Version selector enabled. Building for version: $version_segment"
    end

    # Validate internal links
    _validate_internal_links("docs"; strict=config.strict)

    if render
        cli = Sys.which("quarto")
        cli === nothing && error("Install the Quarto CLI or pass render=false to generate only the project")
        cd("docs") do
            run(`$cli render`)
        end
        return abspath("docs", _output_dir(config))
    end
    return abspath("docs")
end

"""
    quarto_rebuild_all(config::QuartoConfig)

Rebuild the entire documentation site, overwriting existing files.
"""
function quarto_rebuild_all(config::QuartoConfig)
    # Remove existing _quarto.yml to allow regeneration
    isfile("docs/_quarto.yml") && rm("docs/_quarto.yml")

    quarto_build_site(config)
end
