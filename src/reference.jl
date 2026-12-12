# Quarto skips files beginning with "_" or ".". Operators can also contain
# path separators, reserved URL characters or characters forbidden on Windows.
function _page_stem(name)
    occursin(r"^[\p{L}@][\p{L}\p{N}\p{M}_.!@]*$", name) && return String(name)
    "symbol-" * bytes2hex(codeunits(name))
end

_reference_href(name) = "reference/$(_page_stem(name)).qmd"

function _kind(b)
    startswith(string(b.var), "@") && return "Macro"
    target = _doc_target(b)
    target isa Type && return "Type"
    target isa Function && return "Function"
    target isa Module && return "Module"
    "Constant"
end

# Keep binding identity all the way through grouping. Different submodules
# can document the same symbol, including values of different kinds.
function _catalog(config; mod=config.module_name, recursive=config.include_submodules)
    mod === nothing && return nothing
    bindings = unique(_documented_bindings(mod; recursive=recursive))
    config.exports_only && filter!(b -> b.var in names(b.mod), bindings)
    pages = reference_page_names(bindings, mod)
    sort!(bindings; by=b -> lowercase(pages[b]))
    groups = Tuple{ReferenceGroup,Vector{Base.Docs.Binding}}[]
    remaining = copy(bindings)
    if isempty(config.reference)
        for kind in ("Type", "Function", "Macro", "Constant", "Module")
            members = filter(b -> _kind(b) == kind, bindings)
            isempty(members) || push!(groups, (ReferenceGroup(title=kind * "s"), members))
        end
    else
        for group in config.reference
            selectors = [sel isa String ? parse_content_selector(sel) : sel for sel in group.contents]
            members = filter(remaining) do b
                any(sel -> sel isa Function ? sel(b.var) : sel in (b.var, Symbol(pages[b])), selectors)
            end
            isempty(members) || push!(groups, (group, members))
            setdiff!(remaining, members)
        end
        isempty(remaining) || push!(groups, (ReferenceGroup(title="Other"), remaining))
    end
    (; bindings, pages, groups)
end

function _summary(b)
    md = _doc_lookup(b)
    md === nothing && return ""
    _, prose = _short_parts(md)
    text = _truncate_desc(prose, 170)
    replace(text, "|" => "\\|")
end

function _reference_list(catalog)
    io = IOBuffer()
    println(io, """---
title: "API reference"
engine: markdown
sidebar: false
toc-title: "Jump to a group"
toc-depth: 2
repo-actions: false
---

```{=html}
<div class="qdb-filter" hidden>
  <input type="search" class="form-control" placeholder="Filter by name, group or description" aria-label="Filter reference">
  <select class="form-select" aria-label="Jump to a group" hidden>
    <option value="">Jump to a group</option>
  </select>
  <output aria-live="polite"></output>
</div>
```
""")
    anchors = Set{String}()
    for (group, members) in catalog.groups
        slug = strip(replace(lowercase(group.title), r"[^\p{L}\p{N}]+"=>"-"), '-')
        while slug in anchors || isempty(slug)
            slug *= "-1"
        end
        push!(anchors, slug)
        println(io, "## $(group.title) {#sec-$slug .qdb-group}\n")
        isempty(group.desc) || println(io, group.desc, "\n")
        println(io, "| Name | Description |\n|:-----|:------------|")
        for b in members
            label = catalog.pages[b]
            println(io, "| [`$label`]($(_reference_href(label))) | $(_summary(b)) |")
        end
        println(io)
    end
    isempty(catalog.groups) && println(io, "No documented bindings found.\n")
    println(io, "```{=html}\n<script>\n", read(joinpath(@__DIR__, "reference.js"), String), "</script>\n```")
    String(take!(io))
end

"""
    quarto_build_refpage(mod; output="docs/reference.qmd", recursive=false)

Write a searchable API index grouped by binding kind.
"""
function quarto_build_refpage(mod; output="docs/reference.qmd", recursive::Bool=false)
    quarto_build_refpage_grouped(mod, QuartoConfig(module_name=mod); output=output, recursive=recursive)
end

"""
    quarto_build_refpage_grouped(mod, config; output="docs/reference.qmd", recursive=false)

Write the API index using `ReferenceGroup` selectors. Remaining entries appear under Other.
"""
function quarto_build_refpage_grouped(mod::Module, config::QuartoConfig;
                                      output="docs/reference.qmd", recursive=config.include_submodules)
    mkpath(dirname(output))
    write(output, _reference_list(_catalog(config; mod=mod, recursive=recursive)))
end

function _write_reference(config, catalog)
    mod = config.module_name
    mkpath("docs/reference")
    index = _reference_list(catalog)
    index = _autolink_file_content(index, _reference_index(mod, catalog.pages, "reference");
                                   auto=config.autolink, strict=config.strict, source="reference.qmd")
    write("docs/reference.qmd", index)
    siblings = _reference_index(mod, catalog.pages, ".")
    revision = get(ENV, "GITHUB_SHA", config.version.dev_branch)
    for b in catalog.bindings
        name = catalog.pages[b]
        quarto_doc_page(b; name=name, repo=config.repo, revision=revision)
        path = joinpath("docs", _reference_href(name))
        write(path, _autolink_file_content(read(path, String), siblings; self_name=name,
                                           auto=config.autolink, strict=config.strict, source=path))
    end
    # Drop pages from earlier builds only if this generator owns them.
    active = Set(_page_stem(n) * ".qmd" for n in values(catalog.pages))
    for file in setdiff(readdir("docs/reference"), active)
        path = joinpath("docs/reference", file)
        endswith(file, ".qmd") && isfile(path) || continue
        occursin(r"\A---\ntitle: [^\n]+\nengine: markdown\nrepo-actions: false\nqdb-generated: true\n---", read(path, String)) && rm(path)
    end
    inv = _inventory(mod, catalog.bindings, catalog.pages, string(nameof(mod)), detect_version(), "")
    write_inventory(inv, "docs/objects.inv")
end

"""
    quarto_rebuild_reference(config::QuartoConfig)
    quarto_rebuild_reference(mod::Module)

Refresh the API index, pages, cross-references, inventory and matching sidebar.
"""
function quarto_rebuild_reference(config::QuartoConfig)
    config.module_name === nothing && error("QuartoConfig.module_name must be set")
    catalog = _catalog(config)
    _write_reference(config, catalog)
    quarto_yaml_from_config(config; force=true, catalog=catalog)
end

quarto_rebuild_reference(mod::Module) = quarto_rebuild_reference(default_config(mod))
