# Run with julia --project=docs docs/make.jl from the repository root.
using QuartoDocBuilder

include("examples/build_wave.jl")
include("examples/build_report.jl")
write_wave(@__DIR__)

config = QuartoConfig(
    module_name = QuartoDocBuilder,
    repo = "vituri/QuartoDocBuilder.jl",

    site_url = "https://vituri.github.io/QuartoDocBuilder.jl/" * get(ENV, "DOC_VERSION", "dev") * "/",
    logo = "assets/mark.svg",
    description = "Turn docstrings, examples and guides into a searchable website for your Julia package. Start with one function call.",
    home = HomeConfig(
        headline="Build Julia docs with Quarto",
        preview="_wave.qmd",
        links=[
            HomeLink("Design your homepage", "how-to/homepage.qmd", "Build this interactive example from a Julia function and its docstring."),
            HomeLink("Explore the showcase", "showcase.qmd", "Try the API index, an imported manual and native Quarto features."),
            HomeLink("Publish on GitHub Pages", "how-to/deploy-github-pages.qmd", "Build your site automatically and keep past releases available."),
        ],
        body="_home.qmd",
    ),
    exports_only = true,
    checkdocs = :exports,
    strict = true,
    comments = false,
    version = VersionConfig(enabled=true),
    pages = [
        "Feature showcase" => "showcase.qmd",
        "Illustrate a workflow" => "recipes.qmd",
        "Imported manual" => "selectors.md",
    ],
    quarto = Dict(
        "website" => Dict(
            "favicon"=>"assets/mark.svg",
            "search"=>Dict("limit"=>12, "collapse-after"=>3),
            "navbar"=>Dict("left"=>[
                Dict("text"=>"Get started", "href"=>"tutorials/getting-started.qmd"),
                Dict("text"=>"Showcase", "href"=>"showcase.qmd"),
                Dict("text"=>"Guides", "menu"=>[
                    Dict("text"=>"How-to guides", "href"=>"how-to.qmd"),
                    Dict("text"=>"Under the hood", "href"=>"explanation.qmd"),
                    Dict("text"=>"Compare with Documenter", "href"=>"compare.qmd"),
                ]),
                Dict("text"=>"API", "href"=>"reference.qmd"),
                Dict("text"=>"News", "href"=>"news.qmd"),
            ]),
        ),
        "format" => Dict("html" => Dict(
            "css"=>["styles.css", "version-selector.css", "assets/site.css"],
            "code-annotations"=>"hover",
            "smooth-scroll"=>true,
        ))
    ),
    get_started = "tutorials/getting-started.qmd",
    sections = [
        SectionConfig(title="Get started", dir="tutorials", dropdown=false,
                      index_file="tutorials/getting-started.qmd"),
        SectionConfig(title="How-to", dir="how-to"),
        SectionConfig(title="Explanation", dir="explanation")
    ],
    reference = [
        ReferenceGroup(
            title = "Configuration",
            desc = "Types and functions for configuring documentation generation.",
            contents = [:QuartoDocBuilder, :QuartoConfig, :HomeConfig, :HomeLink,
                         :ReferenceGroup, :SectionConfig, :ThemeConfig,
                       :FooterConfig, :NavbarItem, :VersionConfig, :load_config,
                       :default_config, :validate_config, :merge_config,
                       :get_dark_theme, :detect_repo, :detect_version,
                       :determine_version_segment, :is_release_tag,
                       :get_current_tag, :get_current_branch]
        ),
        ReferenceGroup(
            title = "Content Selectors",
            desc = "pkgdown-style helpers for organizing reference pages by matching function names.",
            contents = [:starts_with, :ends_with, :matches, :contains,
                       :has_docstring, :is_exported, :is_function_symbol,
                       :is_type_symbol, :is_const_symbol, :parse_content_selector,
                       :apply_selector, :filter_objects, :group_objects,
                       :auto_group_objects, :autodocs_group, :reference_page_names,
                       :check_missing_docstrings, :documentation_coverage]
        ),
        ReferenceGroup(
            title = "Site Building",
            desc = "Core functions for generating documentation sites.",
            contents = [:quarto_build_site, :quarto_yaml_from_config, :quarto_index,
                       :quarto_git_ignore, :quarto_build_refpage,
                       :quarto_build_refpage_grouped, :quarto_rebuild_reference,
                       :quarto_rebuild_all, :quarto_styles_from_config]
        ),
        ReferenceGroup(
            title = "Docstring Processing",
            desc = "Functions for extracting and formatting Julia docstrings to Quarto format.",
            contents = [:quarto_format, :quarto_doc, :quarto_doc_page,
                       :quarto_doc_short, :quarto_callout_block, :get_objects_from_module]
        ),
        ReferenceGroup(
            title = "Articles & News",
            desc = "Article discovery and changelog generation.",
            contents = [:discover_articles, :discover_articles_recursive, :detect_get_started,
                       :get_article_title, :get_article_info, :ArticleInfo,
                       :get_article_order, :create_article_template, :NewsVersion,
                       :parse_news, :linkify_github_refs,
                       :quarto_news_page, :has_news, :news_summary, :create_news_template]
        ),
        ReferenceGroup(
            title = "Auto-linking",
            desc = "Automatic cross-reference linking in documentation.",
            contents = [:ReferenceIndex, :build_reference_index, :autolink_references,
                       :resolve_reference,
                       :find_undefined_references, :create_reference_report,
                       :link_julia_docs, :ExternalDocsRegistry,
                       :register_external_docs, :get_external_docs_url,
                       :clear_external_docs, :list_external_docs,
                       :register_common_packages, :autolink_external,
                       :ExternalRef, :parse_external_ref, :resolve_external_ref]
        ),
        ReferenceGroup(
            title = "Inventories",
            desc = "Sphinx objects.inv read/write for cross-package linking.",
            contents = [:Inventory, :InventoryItem, :load_inventory,
                       :write_inventory, :generate_inventory, :resolve_inventory]
        ),
        ReferenceGroup(
            title = "Link Checking & Versioning",
            desc = "Utilities for validating docs links and managing multi-version documentation.",
            contents = [:LinkCheckResult, :LinkCheckReport, :extract_links,
                       :extract_links_from_file, :check_link, :check_links,
                       :check_internal_links, :format_linkcheck_report,
                       :write_version_selector_assets,
                       :generate_versions_manifest, :read_versions_manifest]
        ),
        ReferenceGroup(
            title = "GitHub Integration",
            desc = "CI/CD workflow generation and deployment helpers.",
            contents = [:quarto_github_action, :quarto_github_action_simple,
                       :quarto_github_action_versioned, :quarto_makejl_template,
                       :quarto_docs_project_toml, :quarto_setup_instructions,
                       :setup_documentation]
        )
    ],

    footer = FooterConfig(
        left="Developed by [G. Vituri](https://github.com/vituri)",
        right="Built with [QuartoDocBuilder.jl](https://github.com/vituri/QuartoDocBuilder.jl)"
    )
)

write_report(@__DIR__, config)
quarto_build_site(config; root=dirname(@__DIR__), render="--render" in ARGS)
