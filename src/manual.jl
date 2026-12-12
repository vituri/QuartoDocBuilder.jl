# Documenter-style ordered navigation. Native .qmd pages stay in place.
_page_target(item) = item isa Pair ? last(item) : item

function _page_files(pages)
    files = String[]
    for entry in pages
        page = _page_target(entry)
        if page isa AbstractVector
            entry isa Pair && !isempty(page) || throw(ArgumentError("Expected a named, nonempty page group"))
            append!(files, _page_files(page))
        elseif page isa AbstractString && endswith(page, r"\.q?md$") &&
               !isabspath(page) && !(".." in splitpath(page))
            push!(files, page)
        else
            throw(ArgumentError("Expected a relative .md or .qmd page, received $page"))
        end
    end
    files
end

_manual_href(file) = endswith(file, ".md") ? "manual/" * splitext(file)[1] * ".qmd" : file

function _manual_navigation(pages)
    items = _Options[]
    for entry in pages
        page = _page_target(entry)
        if page isa AbstractVector
            push!(items, _Options("section"=>first(entry), "contents"=>_manual_navigation(page)))
        else
            href = _manual_href(page)
            label = entry isa Pair ? first(entry) : get_article_title("docs/$href")
            push!(items, _Options("text"=>label, "href"=>href))
        end
    end
    items
end

function _first_page(items)
    item = first(items)
    haskey(item, "href") ? item["href"] : _first_page(item["contents"])
end

# Resolve names from the catalog rather than evaluating Julia expressions in
# the manual. Only Quarto's native {julia} cells run, during an explicit render.
function _docs_block(body, config, catalog, index, source)
    symbols = Dict{String,Base.Docs.Binding}()
    for (b, name) in catalog.pages
        qualified = _qualified_relative_name(b, config.module_name)
        symbols[name] = symbols[qualified] = symbols["$(nameof(config.module_name)).$qualified"] = b
    end
    blocks = String[]
    for name in strip.(split(body, '\n'))
        (isempty(name) || startswith(name, "#")) && continue
        b = get(symbols, name, nothing)
        b === nothing && error("Unknown @docs entry '$name' in $source. Use one documented binding per line.")
        href = index.entries[catalog.pages[b]]
        push!(blocks, "::: {.qdb-inline}\n\n[`$name`]($href)\n\n" *
                      join(quarto_doc(b), "\n\n") * "\n\n:::")
    end
    join(blocks, "\n\n")
end

# Only accept an explicit module list, never arbitrary Julia assignments.
function _autodocs_names(body, config, catalog, source)
    m = match(r"^\s*Modules\s*=\s*\[([^\]]+)\]\s*$", body)
    m === nothing && error("Expected Modules = [Package, Package.Submodule] in @autodocs in $source")
    modules = filter(!isempty, strip.(split(m[1], ',')))
    names = String[]
    for name in modules
        members = filter(catalog.bindings) do b
            full = _qualified_relative_name(b, config.module_name)
            owner = join([string(nameof(config.module_name)); split(full, '.')[1:end-1]], ".")
            owner == name
        end
        isempty(members) && error("No documented bindings for $name in $source. Check include_submodules and exports_only.")
        append!(names, [catalog.pages[b] for b in members])
    end
    join(names, "\n")
end

function _manual_contents(pages, dest, depth=0)
    lines = String[]
    indent = "    "^depth
    for entry in pages
        page = _page_target(entry)
        if page isa AbstractVector
            push!(lines, "$indent- $(first(entry))")
            push!(lines, _manual_contents(page, dest, depth + 1))
        else
            file = endswith(page, ".md") ? "docs/src/$page" : "docs/$page"
            label = entry isa Pair ? first(entry) : get_article_title(file)
            href = replace(relpath("docs/" * _manual_href(page), dirname(dest)), '\\'=>'/')
            push!(lines, "$indent- [$label]($href)")
        end
    end
    join(lines, "\n")
end

function _convert_manual(text, source, dest, config, catalog)
    base = replace(relpath("docs/reference", dirname(dest)), '\\'=>'/')
    index = _reference_index(config.module_name, catalog.pages, base)
    # Consume other fences whole, including four-backtick examples of @docs.
    fence = r"(?ms)^(`{3,}|~{3,})([^\n]*)\n(.*?)^\1[ \t]*$"
    text = replace(text, fence => token -> begin
        m = match(fence, token)
        _, info, code = m.captures
        directive = strip(info)
        if directive in ("@docs", "@autodocs")
            body = directive == "@docs" ? code : _autodocs_names(code, config, catalog, source)
            return _docs_block(body, config, catalog, index, source)
        elseif directive == "@index" && isempty(strip(code))
            return join(("- [`$name`]($(index.entries[name]))" for name in sort(collect(values(catalog.pages)))), "\n")
        elseif directive == "@contents" && isempty(strip(code))
            return _manual_contents(config.pages, dest)
        elseif directive in ("@example", "@setup")
            hidden = directive == "@setup" ? "#| include: false\n" : ""
            return "```{julia}\n$hidden$code```"
        elseif startswith(directive, "@")
            error("Unsupported $directive in $source. Use a native Quarto cell or an unnamed @example or @setup.")
        end
        token
    end)
    text = _autolink_file_content(text, index; auto=config.autolink, strict=config.strict, source=source)
    masked, examples = _mask_regions(text, fence)
    masked = replace(masked, r"(?<=\]\()(?!(?:[a-zA-Z]+:|/))[^)\s#?]+\.md(?=[#?)])" =>
                     link -> splitext(link)[1] * ".qmd")
    _unmask_regions(masked, examples)
end

function _write_manual(config, catalog)
    files = _page_files(config.pages)
    allunique(files) || throw(ArgumentError("Duplicate page in pages"))
    for page in files
        if endswith(page, ".qmd")
            isfile("docs/$page") || error("Missing manual page docs/$page")
            continue
        end
        source = joinpath("docs", "src", page)
        dest = joinpath("docs", _manual_href(page))
        isfile(source) || error("Missing Markdown source $source")
        body = _convert_manual(replace(read(source, String), "\r\n"=>"\n"), source, dest, config, catalog)
        mkpath(dirname(dest))
        _write_starter(dest, body) || error("Refusing to replace edited page $dest. Edit $source or use a .qmd page.")
    end
end
