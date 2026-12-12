using Test
using QuartoDocBuilder

# ---------------------------------------------------------------------------
# Sample module with cross-references and an intentionally broken one
# ---------------------------------------------------------------------------
module AutolinkSample
export alpha_func, beta_func, gamma_func

"""
    alpha_func(x)

Primary entry point. See `beta_func` for the next step and `ghost_function` for
something that does not exist.

```julia
# code block — backticks here should NOT be linked: `beta_func`
result = alpha_func(1)
```
"""
alpha_func(x) = x

"""
    beta_func(x)

Second step. Calls `alpha_func` internally.
"""
beta_func(x) = x

"""
    gamma_func(x)

Final step. Uses both `alpha_func` and `beta_func`.
"""
gamma_func(x) = x
end

# ---------------------------------------------------------------------------
# Local copy of the helper used in runtests.jl (must not import from there)
# ---------------------------------------------------------------------------
function with_temp_project(f::Function)
    mktempdir() do dir
        cd(dir) do
            f(dir)
        end
    end
end

# ---------------------------------------------------------------------------
# Helper: build a minimal site and return the docs/ dir path
# ---------------------------------------------------------------------------
function build_sample_site(; autolink::Bool=true, strict::Bool=false)
    write("README.md", "# AutolinkSample\n\nWelcome.\n")

    config = QuartoConfig(
        module_name = AutolinkSample,
        repo = "user/AutolinkSample.jl",
        reference = [
            ReferenceGroup(title="All", contents=[:alpha_func, :beta_func, :gamma_func])
        ],
        comments = false,
        news = false,
        autolink = autolink,
        strict = strict
    )
    quarto_build_site(config)
    "docs"
end

# ===========================================================================
@testset "AutolinkSample build tests" begin

    # -----------------------------------------------------------------------
    @testset "autolink=true: sibling-relative links inside reference pages" begin
        with_temp_project() do _
            build_sample_site(autolink=true)

            alpha_page = read("docs/reference/alpha_func.qmd", String)
            beta_page  = read("docs/reference/beta_func.qmd", String)
            gamma_page = read("docs/reference/gamma_func.qmd", String)

            # beta_func is mentioned in alpha_func's docstring; should be a
            # sibling-relative link (NOT "reference/beta_func.qmd")
            @test occursin("[`beta_func`](./beta_func.qmd)", alpha_page) ||
                  occursin("[`beta_func`](beta_func.qmd)", alpha_page)

            # alpha_func is mentioned in beta_func's docstring
            @test occursin("[`alpha_func`](./alpha_func.qmd)", beta_page) ||
                  occursin("[`alpha_func`](alpha_func.qmd)", beta_page)

            # gamma_func mentions both
            @test occursin("alpha_func", gamma_page)
            @test occursin("beta_func", gamma_page)

            # Self-reference: alpha_func page should NOT link alpha_func to itself
            # (the entry for self is deleted from the index before autolinking)
            # Check that alpha_func doesn't appear as a link target pointing to itself
            @test !occursin("[`alpha_func`](./alpha_func.qmd)", alpha_page) &&
                  !occursin("[`alpha_func`](alpha_func.qmd)", alpha_page)

            # Sibling links must NOT use the "reference/" prefix
            @test !occursin("reference/reference/", alpha_page)
            @test !occursin("reference/reference/", beta_page)
            @test !occursin("reference/reference/", gamma_page)
        end
    end

    # -----------------------------------------------------------------------
    @testset "build writes objects.inv and resources entry" begin
        with_temp_project() do _
            build_sample_site(autolink=true)

            # objects.inv is emitted and parseable.
            @test isfile("docs/objects.inv")
            inv = QuartoDocBuilder.load_inventory("docs/objects.inv")
            names = [it.name for it in inv.items]
            @test "AutolinkSample.alpha_func" in names
            @test "AutolinkSample.beta_func" in names
            @test "AutolinkSample.gamma_func" in names

            # URIs follow the reference/<name>.html#sec-doc layout.
            alpha = inv.items[findfirst(it -> it.name == "AutolinkSample.alpha_func", inv.items)]
            @test alpha.uri == "reference/alpha_func.html#sec-doc"

            # _quarto.yml registers objects.inv as a resource so Quarto copies it.
            yaml = read("docs/_quarto.yml", String)
            @test occursin("resources:", yaml)
            @test occursin("objects.inv", yaml)
        end
    end

    # -----------------------------------------------------------------------
    @testset "autolink=true: no double-links in reference.qmd" begin
        with_temp_project() do _
            build_sample_site(autolink=true)

            ref_page = read("docs/reference.qmd", String)

            # Must not contain nested link syntax like [[`foo`](...)
            @test !occursin("[[`", ref_page)

            # Must not contain reference/reference/ paths
            @test !occursin("reference/reference/", ref_page)
        end
    end

    # -----------------------------------------------------------------------
    @testset "autolink=true: fenced code blocks are not linkified" begin
        with_temp_project() do _
            build_sample_site(autolink=true)

            alpha_page = read("docs/reference/alpha_func.qmd", String)

            # The code block in alpha_func's docstring contains the literal text
            # "`beta_func`". After autolinking, it must remain plain inside the fence.
            # We locate the fenced block and confirm no link was inserted there.
            m = match(r"```[\s\S]*?```", alpha_page)
            if m !== nothing
                fence_text = m.match
                @test !occursin("[`beta_func`]", fence_text)
            end
        end
    end

    # -----------------------------------------------------------------------
    @testset "autolink=false: backtick references remain plain" begin
        with_temp_project() do _
            build_sample_site(autolink=false)

            beta_page = read("docs/reference/beta_func.qmd", String)

            # With autolinking off, "`alpha_func`" should not be a markdown link
            @test !occursin("[`alpha_func`](", beta_page)
        end
    end

    # -----------------------------------------------------------------------
    @testset "strict=false: broken link emits warning but does not throw" begin
        with_temp_project() do _
            write("README.md", "# AutolinkSample\n\nWelcome.\n")

            config = QuartoConfig(
                module_name = AutolinkSample,
                repo = "user/AutolinkSample.jl",
                comments = false,
                news = false,
                autolink = false,
                strict = false
            )

            # Build succeeds (no throw) even with ghost_function reference which
            # will never resolve to a file (it's not a documented binding).
            # Then inject a broken link and confirm _validate_internal_links
            # only warns (does not throw) when strict=false.
            quarto_build_site(config)

            ref_page = "docs/reference.qmd"
            existing = read(ref_page, String)
            write(ref_page, existing * "\n[broken](reference/nonexistent.qmd)\n")

            # strict=false should warn but not throw
            warned = false
            try
                @test_logs (:warn,) QuartoDocBuilder._validate_internal_links("docs"; strict=false)
                warned = true
            catch
                warned = false
            end
            @test warned
        end
    end

    # -----------------------------------------------------------------------
    @testset "strict=true: broken internal link causes error" begin
        with_temp_project() do _
            write("README.md", "# AutolinkSample\n\nWelcome.\n")

            config = QuartoConfig(
                module_name = AutolinkSample,
                repo = "user/AutolinkSample.jl",
                comments = false,
                news = false,
                autolink = false,
                strict = true
            )

            # Build base site first (strict=false so it won't throw on its own)
            config_permissive = QuartoConfig(
                module_name = AutolinkSample,
                repo = "user/AutolinkSample.jl",
                comments = false,
                news = false,
                autolink = false,
                strict = false
            )
            quarto_build_site(config_permissive)

            # Now manually inject a broken link into a generated file
            ref_page = "docs/reference.qmd"
            existing = read(ref_page, String)
            write(ref_page, existing * "\n[broken link](reference/missing.qmd)\n")

            # Re-running validation alone via the private helper should throw
            err = try
                QuartoDocBuilder._validate_internal_links("docs"; strict=true)
                nothing
            catch e
                e
            end

            @test err isa ErrorException
            @test occursin("missing.qmd", sprint(showerror, err))
        end
    end

    # -----------------------------------------------------------------------
    @testset "strict=true error message names missing target" begin
        with_temp_project() do _
            write("README.md", "# AutolinkSample\n\nWelcome.\n")

            config_permissive = QuartoConfig(
                module_name = AutolinkSample,
                repo = "user/AutolinkSample.jl",
                comments = false,
                news = false,
                autolink = false,
                strict = false
            )
            quarto_build_site(config_permissive)

            ref_page = "docs/reference.qmd"
            existing = read(ref_page, String)
            write(ref_page, existing * "\n[see this](reference/does_not_exist.qmd)\n")

            err = try
                QuartoDocBuilder._validate_internal_links("docs"; strict=true)
                nothing
            catch e
                e
            end

            @test err !== nothing
            @test occursin("does_not_exist.qmd", sprint(showerror, err))
        end
    end

end

@testset "Native Quarto options round-trip" begin
    with_temp_project() do _
        write("settings.toml", """
        [project]
        sitename = 'API: "α"'
        description = "Tools for Julia"
        site_url = "https://example.com/pkg/"
        repo = "author/Pkg.jl"
        [quarto.website.search]
        limit = 42
        [quarto.format.html]
        code-fold = true
        [quarto.project]
        output-dir = "public"
        """)
        config = merge_config(load_config("settings.toml"), QuartoConfig(
            module_name=AutolinkSample, version=VersionConfig(dev_branch="trunk"),
            quarto=Dict("website"=>Dict("search"=>Dict("copy-button"=>false)))))
        quarto_build_site(config)
        doc = QuartoDocBuilder.YAML.load_file("docs/_quarto.yml")
        website = doc["website"]
        @test website["title"] == "API: \"α\""
        @test website["search"]["limit"] == 42
        @test website["search"]["copy-button"] === false
        @test website["search"]["keyboard-shortcut"] == ["/"]
        @test website["open-graph"] === true
        @test website["repo-branch"] == "trunk"
        @test website["repo-subdir"] == "docs"
        @test doc["format"]["html"]["code-fold"] === true
        @test doc["project"]["output-dir"] == "public"
        @test "public/" in readlines("docs/.gitignore")
        @test doc["project"]["resources"] == ["objects.inv"]
    end
end

@testset "Documenter links, method sections and source locations" begin
    index = build_reference_index(AutolinkSample)
    link = QuartoDocBuilder._autolink_file_content
    md = "[`alpha_func`](@ref) [second](@ref beta_func)\n\n```julia\n[missing](@ref)\n```\n"
    rendered = link(md, index; auto=false, strict=true)
    @test occursin("[`alpha_func`](reference/alpha_func.qmd)", rendered)
    @test occursin("[second](reference/beta_func.qmd)", rendered)
    @test occursin("[missing](@ref)", rendered)
    @test_throws ErrorException link("[missing](@ref)", index; strict=true)
    @test resolve_reference("Other.alpha_func", index) === nothing
    mktempdir() do dir
        cd(dirname(@__DIR__)) do
            quarto_doc_page(bind(:multi_method); dir=dir, repo="user/pkg", revision="topic")
            page = read(joinpath(dir, "multi_method.qmd"), String)
            @test occursin("## Method 2", page)
            @test occursin("github.com/user/pkg/blob/topic/test/test_format.jl#L", page)
            @test !occursin("docblock", page)
        end
    end
    with_temp_project() do _
        quarto_build_site(AutolinkSample)
        write("docs/reference/mine.qmd", "Manual page")
        quarto_build_site(SampleDocsPackage)
        @test !isfile("docs/reference/alpha_func.qmd")
        @test isfile("docs/reference/mine.qmd")
    end
end

@testset "Opt-in documentation checks run before writing files" begin
    with_temp_project() do _
        @test_throws ArgumentError quarto_build_site(SampleDocsPackage; checkdocs=:unknown)
        @test_throws ErrorException quarto_build_site(SampleDocsPackage; checkdocs=:exports, strict=true)
        @test_throws ErrorException quarto_build_site(AutolinkSample; doctest=(m; manual) -> false)
        @test !isdir("docs")
        calls = []
        quarto_build_site(AutolinkSample; checkdocs=:exports, strict=true,
                          doctest=(m; manual) -> push!(calls, (m, manual)))
        @test calls == [(AutolinkSample, false)]
    end
end

@testset "Editable README landing page" begin
    with_temp_project() do _
        write("README.md", "# AutolinkSample\n\nFirst paragraph.\n\n## Usage\n\nTry `alpha_func`.")
        quarto_build_site(AutolinkSample)
        page = read("docs/index.qmd", String)
        @test occursin(".qdb-intro", page)
        @test occursin("reference/alpha_func.qmd", page)
        @test count("First paragraph.", page) == 1
        write("README.md", "# AutolinkSample\n\nSecond paragraph.")
        quarto_build_site(AutolinkSample)
        updated = read("docs/index.qmd", String)
        @test occursin("Second paragraph.", updated)
        modified = replace(updated, "Second"=>"My own")
        write("docs/index.qmd", modified)
        quarto_build_site(AutolinkSample)
        @test read("docs/index.qmd", String) == modified
    end
end

@testset "Ordered manual with Markdown imports" begin
    with_temp_project() do _
        mkpath("docs/src/guide")
        write("docs/first.qmd", "# First\n\nManual")
        source = """
        # Examples

        See [next](../more.md#details) and [`beta_func`](@ref).

        ```@docs
        AutolinkSample.alpha_func
        ```

        ```@setup
        x = 3
        ```

        ```@example
        x + 1
        ```

        ````markdown
        ```@docs
        missing_function
        ```
        ````
        """
        write("docs/src/guide/test.md", source)
        write("docs/src/more.md", "# More\n\n## Details\n\nRead `alpha_func`.")
        pages = ["first.qmd", "Guide"=>["Code"=>"guide/test.md", "more.md"]]
        quarto_build_site(AutolinkSample; pages=pages, strict=true)
        manual = read("docs/manual/guide/test.qmd", String)
        @test read("docs/src/guide/test.md", String) == source
        @test occursin("../../reference/beta_func.qmd", manual)
        @test occursin("Primary entry point", manual)
        @test occursin("../more.qmd#details", manual)
        @test occursin("#| include: false", manual)
        @test occursin("```{julia}\nx + 1", manual)
        @test occursin("missing_function", manual)
        website = QuartoDocBuilder.YAML.load_file("docs/_quarto.yml")["website"]
        side = website["sidebar"][1]["contents"]
        @test side[2]["contents"][1]["text"] == "Code"
        @test side[1]["href"] == "first.qmd"
        @test_throws ArgumentError quarto_build_site(AutolinkSample; pages=["../bad.md"])
        write("docs/manual/more.qmd", "# Handwritten")
        @test_throws ErrorException quarto_build_site(AutolinkSample; pages=pages)
        @test read("docs/manual/more.qmd", String) == "# Handwritten"
    end
end

@testset "Theme settings reach the bundled palette" begin
    with_temp_project() do _
        mkpath("docs")
        write("docs/custom.scss", "// Author file")
        quarto_styles_from_config(QuartoConfig())
        @test read("docs/custom.scss", String) == "// Author file"
        rm("docs/custom.scss")
        quarto_styles_from_config(QuartoConfig(theme=ThemeConfig(primary="#223366", bg="#fffefa", font_heading="Georgia, serif")))
        css = read("docs/styles.css", String)
        @test occursin("--qdb-link: #223366;", css)
        @test occursin("--qdb-paper: #fffefa;", css)
        @test occursin("--qdb-display: Georgia, serif;", css)
        @test startswith(read("docs/custom.scss", String), "/*-- scss:defaults --*/")
    end
end

@testset "Documenter automatic blocks" begin
    with_temp_project() do _
        mkpath("docs/src")
        write("docs/src/start.md", "# Start\n\n```@contents\n```\n\n```@index\n```\n")
        write("docs/src/api.md", "# API\n\n```@autodocs\nModules = [AutolinkSample]\n```\n")
        pages = ["start.md", "Library"=>["api.md"]]
        quarto_build_site(AutolinkSample; pages=pages, strict=true)
        index = read("docs/manual/start.qmd", String)
        @test occursin("[API](api.qmd)", index)
        @test occursin("[`alpha_func`](../reference/alpha_func.qmd)", index)
        @test occursin("Primary entry point", read("docs/manual/api.qmd", String))
        write("docs/src/api.md", "```@autodocs\nModules = [Unknown]\n```\n")
        @test_throws ErrorException quarto_build_site(AutolinkSample; pages=pages)
    end
end

@testset "Homepage partials and shortcuts" begin
    with_temp_project() do _
        mkpath("docs")
        write("README.md", "# Package\n\nSummary.\n\nLong README.")
        write("docs/_example.qmd", "Example")
        write("docs/_start.qmd", "A custom guide")
        write("settings.toml", """
        [home]
        headline = "Time & space <3"
        preview = "_example.qmd"
        body = "_start.qmd"
        [[home.links]]
        title = "Browse"
        href = "reference.qmd"
        description = "Look up a method."
        """)
        config = merge_config(load_config("settings.toml"), QuartoConfig(module_name=AutolinkSample))
        quarto_build_site(config)
        page = read("docs/index.qmd", String)
        @test occursin("Time &amp; space &lt;3", page)
        @test occursin("Summary.", page)
        @test occursin("{{< include \"_example.qmd\" >}}", page)
        @test occursin("{{< include \"_start.qmd\" >}}", page)
        @test occursin("[Browse](reference.qmd)", page)
        @test occursin("Look up a method.", page)
        @test !occursin("Long README.", page)
        @test !occursin("qdb-book", page)
        reset = merge_config(config, QuartoConfig(home=HomeConfig()))
        quarto_build_site(reset)
        @test occursin("Long README.", read("docs/index.qmd", String))
        for file in ["missing.qmd", "../README.md", abspath("README.md")]
            @test_throws ArgumentError quarto_build_site(AutolinkSample; home=HomeConfig(preview=file))
        end
    end
end

@testset "A section can open directly on its first lesson" begin
    with_temp_project() do _
        mkpath("docs/tutorials")
        start = "tutorials/first.qmd"
        write("docs/$start", "---\ntitle: First lesson\norder: 2\n---\n")
        write("docs/tutorials/later.qmd", "---\ntitle: Next lesson\norder: 1\n---\n")
        for dropdown in (true, false)
            section = SectionConfig(title="Learn", dir="tutorials", index_file=start, dropdown=dropdown)
            quarto_build_site(AutolinkSample; sections=[section], get_started=start)
            site = QuartoDocBuilder.YAML.load_file("docs/_quarto.yml")["website"]
            entries = site["sidebar"][1]["contents"]
            @test [e["text"] for e in entries] == ["First lesson", "Next lesson"]
            @test !isfile("docs/tutorials.qmd")
            navbar = site["navbar"]["left"]
            @test count(e -> get(e, "href", "") == start, navbar) == 1
            if dropdown
                @test navbar[2]["menu"] == entries
            end
        end
    end
end

@testset "Changelog preserves literal GitHub references" begin
    literal = "`@docs`, ```@ref``` and `#42` from [@author](https://example.org)"
    @test linkify_github_refs(literal, "owner/repo") == literal
    @test linkify_github_refs("$literal by @author in #42", "owner/repo") ==
          "$literal by [@author](https://github.com/author) in [#42](https://github.com/owner/repo/issues/42)"
end
