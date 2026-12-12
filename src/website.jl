# Build the project as data so user-supplied labels, URLs and options survive
# YAML quoting, and the CLI sees a single value for each option.
const _Options = OrderedDict{String,Any}

function _merge_options(base::AbstractDict, overrides::AbstractDict)
    result = _Options(base)
    for (key, value) in overrides
        old = get(base, key, nothing)
        result[key] = old isa AbstractDict && value isa AbstractDict ?
                      _merge_options(old, value) : value
    end
    result
end

function _sitename(config)
    !isempty(config.sitename) && return config.sitename
    config.module_name === nothing ? "Documentation" : "$(nameof(config.module_name)).jl"
end

_output_dir(config) = get(get(config.quarto, "project", Dict()), "output-dir", config.output_dir)
_section_index(s) = isempty(s.index_file) ? "$(s.dir).qmd" : s.index_file
_section_pages(s) = sort(discover_articles("docs/$(s.dir)"); by=f -> get_article_order("docs/$f"))

function _nav_item(item)
    result = _Options()
    isempty(item.text) || (result["text"] = item.text)
    isempty(item.icon) || (result["icon"] = item.icon)
    isempty(item.href) || (result["href"] = item.href)
    isempty(item.menu) || (result["menu"] = _nav_item.(item.menu))
    result
end

function _navigation(config, catalog)
    nav = _Options()
    _should_apply_default_styles(config.theme) && (nav["background"] = "light")
    isempty(config.logo) || (nav["logo"] = config.logo)
    left = _Options[]
    if !isempty(config.get_started)
        push!(left, _Options("text"=>"Get started", "href"=>config.get_started))
    end
    sidebars = _Options[]
    if !isempty(config.pages)
        manual = _manual_navigation(config.pages)
        push!(sidebars, _Options("title"=>"Manual", "style"=>"docked", "contents"=>manual))
        push!(left, _Options("text"=>"Manual", "href"=>_first_page(manual)))
    end
    for section in sort(config.sections; by=s -> s.order)
        pages = _section_pages(section)
        index = _section_index(section)
        isempty(pages) && !isfile("docs/$index") && continue
        # An existing article can introduce a section directly. Keep it first,
        # even if a different article has a lower order, and list it only once.
        article_index = index in pages
        filter!(!=(index), pages)
        first_label = article_index ? get_article_title("docs/$index") : section.title
        overview = _Options("text"=>first_label, "href"=>index)
        entries = [_Options("text"=>get_article_title("docs/$f"), "href"=>f) for f in pages]
        if section.dropdown && 0 < length(pages) <= section.dropdown_limit
            menu = article_index ? [overview; entries] : [_Options("text"=>"Overview", "href"=>index); entries]
            push!(left, _Options("text"=>section.title, "menu"=>menu))
        elseif index != config.get_started
            push!(left, _Options("text"=>section.title, "href"=>index))
        end
        section.sidebar && push!(sidebars, _Options("title"=>section.title,
            "style"=>"docked", "contents"=>[overview; entries]))
    end
    push!(left, _Options("text"=>"Reference", "href"=>"reference.qmd"))
    contents = Any[_Options("text"=>"API index", "href"=>"reference.qmd")]
    if catalog !== nothing
        for (group, members) in catalog.groups
            links = [_Options("text"=>catalog.pages[b], "href"=>_reference_href(catalog.pages[b])) for b in members]
            push!(contents, _Options("section"=>group.title, "contents"=>links))
        end
    end
    push!(sidebars, _Options("title"=>"Reference", "style"=>"docked",
                             "collapse-level"=>1, "contents"=>contents))
    if config.news && isfile(config.news_file) && isfile("docs/news.qmd")
        push!(left, _Options("text"=>"News", "href"=>"news.qmd"))
    end
    append!(left, _nav_item.(config.navbar_left))
    nav["left"] = left
    isempty(config.navbar_right) || (nav["right"] = _nav_item.(config.navbar_right))
    if !isempty(config.repo)
        nav["tools"] = [_Options("icon"=>"github", "href"=>"https://github.com/$(config.repo)",
                                 "text"=>"Source")]
    end
    nav, sidebars
end

function _website(config, catalog)
    nav, sidebars = _navigation(config, catalog)
    website = _Options(
        "title"=>_sitename(config), "page-navigation"=>true, "bread-crumbs"=>true,
        "back-to-top-navigation"=>true, "reader-mode"=>true,
        "search"=>_Options("type"=>"overlay", "show-item-context"=>"tree",
                           "keyboard-shortcut"=>["/"], "copy-button"=>true),
        "navbar"=>nav, "sidebar"=>sidebars)
    isempty(config.description) || (website["description"] = config.description)
    if !isempty(config.site_url)
        website["site-url"] = config.site_url
        website["open-graph"] = true
        website["twitter-card"] = true
    end
    if !isempty(config.repo)
        website["repo-url"] = "https://github.com/$(config.repo)"
        website["repo-actions"] = ["edit", "issue"]
        website["repo-branch"] = config.version.dev_branch
        website["repo-subdir"] = "docs"
    end
    repo = isempty(config.giscus_repo) ? config.repo : config.giscus_repo
    if config.comments && !isempty(repo)
        website["comments"] = _Options("giscus"=>_Options("repo"=>repo, "reactions-enabled"=>true,
                                            "loading"=>"lazy", "mapping"=>"pathname"))
    end
    footer = config.footer
    website["page-footer"] = _is_default_footer(footer) ?
        "Built with [Quarto](https://quarto.org/) and [QuartoDocBuilder.jl](https://github.com/vituri/QuartoDocBuilder.jl)" :
        _Options(string(k)=>getfield(footer,k) for k in fieldnames(FooterConfig) if !isempty(getfield(footer,k)))
    website
end

function _html(config)
    theme = config.theme
    light = isempty(theme.bootswatch) ? "default" : theme.bootswatch
    style(name) = _has_custom_theme_scss(theme) ? [name, "custom.scss"] : name
    html = _Options(
        "theme"=>theme.dark_mode ? _Options("light"=>style(light), "dark"=>style(get_dark_theme(light))) : style(light),
        "css"=>["styles.css"], "code-copy"=>true, "code-overflow"=>"wrap",
        "anchor-sections"=>true, "preview-links"=>true, "toc"=>true,
        "toc-depth"=>3, "toc-expand"=>true)
    if _should_apply_default_styles(theme)
        html["grid"] = _Options("sidebar-width"=>"285px", "body-width"=>"800px", "margin-width"=>"220px")
    end
    if !isempty(theme.code_highlight)
        html["highlight-style"] = theme.dark_mode && theme.code_highlight == "github" ?
            _Options("light"=>"github", "dark"=>"github-dark") : theme.code_highlight
    end
    if config.version.enabled
        push!(html["css"], "version-selector.css")
        html["include-after-body"] = [_Options("text"=>"<script src=\"/version-selector.js\"></script>")]
    end
    html
end

# Execution fields predate support for native types and also accept "auto" and "refresh".
_exec_value(s) = s == "false" ? false : s == "true" ? true : s

"""
    quarto_yaml_from_config(config::QuartoConfig; force=false)

Write `docs/_quarto.yml`. Use `config.quarto` to override any nested Quarto option,
including search, code folding, branding, language or extra resources.
"""
function quarto_yaml_from_config(config::QuartoConfig; force::Bool=false, catalog=_catalog(config))
    _ensure_docs_dir()
    path = "docs/_quarto.yml"
    if isfile(path) && !force
        @warn "$path already exists! Use force=true to overwrite."
        return nothing
    end
    defaults = _Options(
        "project"=>_Options("type"=>"website", "output-dir"=>config.output_dir,
                            "resources"=>["objects.inv"]),
        "execute"=>_Options("freeze"=>_exec_value(config.freeze), "cache"=>_exec_value(config.cache),
                            "warning"=>_exec_value(config.warning)),
        "website"=>_website(config, catalog), "engine"=>"julia", "format"=>_Options("html"=>_html(config)))
    if any(page -> endswith(page, ".md"), _page_files(config.pages))
        defaults["project"]["render"] = ["**/*.qmd", "!src/**"]
    end
    YAML.write_file(path, _merge_options(defaults, config.quarto))
end
