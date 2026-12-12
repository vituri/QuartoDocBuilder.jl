# Real CLI smoke test. No network or Julia notebook kernel needed for this fixture.
@testset "Rendered Quarto website" begin
    with_temp_project() do _
        write("README.md", "# AutolinkSample\n\nBuild a site for `alpha_func`.\n")
        mkpath("docs/src")
        write("docs/src/intro.md", "# Introduction\n\nSee [`beta_func`](@ref).\n\n```@docs\nalpha_func\n```\n")
        write("docs/_plot.qmd", "**Included example**")
        site = quarto_build_site(AutolinkSample;
            home=HomeConfig(preview="_plot.qmd", links=[HomeLink("Explore", "reference.qmd", "Search")]),
            pages=["intro.md"], strict=true, render=true, repo="user/example",
            version=VersionConfig(enabled=true), theme=ThemeConfig(primary="#215899"))
        @test site == abspath("docs/site")
        @test isfile(joinpath(site, "objects.inv"))
        @test isfile(joinpath(site, "version-selector.js"))
        @test occursin("alpha_func", read(joinpath(site, "search.json"), String))
        home = read(joinpath(site, "index.html"), String)
        @test occursin("qdb-lead", home)
        @test occursin("Included example", home)
        @test occursin("class=\"qdb-paths\"", home)
        @test occursin("class=\"qdb-path\"", home)
        @test occursin("reference/alpha_func.html", home)
        index = read(joinpath(site, "reference.html"), String)
        @test occursin("qdb-filter", index)
        @test occursin("qdb-group", index)
        @test occursin("Jump to a group", index)
        @test !occursin("id=\"quarto-sidebar\"", index)
        @test occursin("id=\"TOC\"", index)
        detail = read(joinpath(site, "reference", "alpha_func.html"), String)
        @test occursin("id=\"sec-doc\"", detail)
        @test occursin("id=\"quarto-sidebar\"", detail)
        @test occursin("API index", detail)
        @test occursin("beta_func.html", detail)
        @test occursin("../version-selector.js", detail)
        manual = read(joinpath(site, "manual", "intro.html"), String)
        @test occursin("../reference/beta_func.html", manual)
        @test occursin("Primary entry point", manual)
        @test !isfile(joinpath(site, "src", "intro.html"))
    end
end
