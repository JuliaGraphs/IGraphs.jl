@testitem "igraph algorithm dispatch" begin
    using Graphs
    using IGraphs
    using Test

    @testset "centrality algorithms" begin
        g = path_graph(4)

        pr = pagerank(g, IGraphAlg())
        @test length(pr) == nv(g)
        @test all(isfinite, pr)
        @test sum(pr) ≈ 1.0

        bc = betweenness_centrality(g, IGraphAlg())
        @test length(bc) == nv(g)
        @test all(isfinite, bc)
        @test bc[2] ≈ bc[3]
        @test bc[2] > bc[1]

        cn = core_number(g, IGraphAlg())
        @test cn == fill(1, nv(g))

        cc = closeness_centrality(g, IGraphAlg())
        @test length(cc) == nv(g)
        @test all(isfinite, cc)

        ec = eigenvector_centrality(g, IGraphAlg())
        @test length(ec) == nv(g)
        @test all(isfinite, ec)
    end

    @testset "modularity and components" begin
        g = SimpleGraph(5)
        add_edge!(g, 1, 2)
        add_edge!(g, 4, 5)

        q = modularity(g, [1, 1, 2, 3, 3], IGraphAlg())
        @test isfinite(q)
        @test_throws DimensionMismatch modularity(g, [1, 1], IGraphAlg())

        comps = connected_components(g, IGraphAlg())
        @test Set(Tuple.(comps)) == Set([(1, 2), (3,), (4, 5)])

        dg = SimpleDiGraph(4)
        add_edge!(dg, 1, 2)
        add_edge!(dg, 2, 1)
        add_edge!(dg, 2, 3)
        add_edge!(dg, 3, 4)
        add_edge!(dg, 4, 3)
        strong = strongly_connected_components(dg, IGraphAlg())
        @test Set(Tuple.(strong)) == Set([(1, 2), (3, 4)])
    end

    @testset "parameter validation" begin
        g = path_graph(3)
        @test_throws ArgumentError pagerank(g, IGraphAlg(); α=1.5)
        @test_throws ArgumentError betweenness_centrality(g, IGraphAlg(); endpoints=true)
    end
end
