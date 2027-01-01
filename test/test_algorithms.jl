@testitem "igraph algorithm dispatch" begin
    using Graphs
    using IGraphs
    using Test

    @testset "distance and centrality algorithms" begin
        g = path_graph(4)

        @test diameter(g, IGraphAlg()) == 3
        @test radius(g, IGraphAlg()) == 2

        pr = pagerank(g, IGraphAlg())
        @test pagerank(g, 0.85, IGraphAlg()) ≈ pr
        @test length(pr) == nv(g)
        @test all(isfinite, pr)
        @test sum(pr) ≈ 1.0

        bc = betweenness_centrality(g, IGraphAlg())
        @test length(bc) == nv(g)
        @test all(isfinite, bc)
        @test bc[2] ≈ bc[3]
        @test bc[2] > bc[1]

        @test core_number(g, IGraphAlg()) == fill(1, nv(g))

        cc = closeness_centrality(g, IGraphAlg())
        @test length(cc) == nv(g)
        @test cc ≈ closeness_centrality(g)

        ec = eigenvector_centrality(g, IGraphAlg())
        @test length(ec) == nv(g)
        @test all(isfinite, ec)
        @test ec[2] ≈ ec[3]
    end

    @testset "modularity, connectivity, and isomorphism" begin
        g = SimpleGraph(5)
        add_edge!(g, 1, 2)
        add_edge!(g, 4, 5)

        q = modularity(g, [1, 1, 2, 3, 3], IGraphAlg())
        @test isfinite(q)
        @test_throws DimensionMismatch modularity(g, [1, 1], IGraphAlg())

        comps = connected_components(g, IGraphAlg())
        @test Set(Tuple.(comps)) == Set([(1, 2), (3,), (4, 5)])
        @test weakly_connected_components(g, IGraphAlg()) == comps
        @test !is_connected(g, IGraphAlg())
        @test is_weakly_connected(g, IGraphAlg()) == is_connected(g, IGraphAlg())

        @test has_isomorph(path_graph(4), path_graph(4), IGraphAlg())
        @test !has_isomorph(path_graph(4), star_graph(4), IGraphAlg())
    end

    @testset "direct IGraph inputs and limitations" begin
        g = IGraph(path_graph(4))
        @test diameter(g, IGraphAlg()) == 3
        @test pagerank(g, IGraphAlg()) ≈ pagerank(path_graph(4), IGraphAlg())
        @test_throws ArgumentError connected_components(SimpleDiGraph(3), IGraphAlg())
        @test_throws ArgumentError diameter(IGraph(path_digraph(4)), IGraphAlg())
        @test :diameter in igraphalg_methods()
        @test :pagerank in igraphalg_methods()
        @test_throws ArgumentError has_isomorph(
            path_graph(3), path_graph(3), IGraphAlg(); vertex_relation=(u, v) -> true
        )

        with_loop = SimpleGraph(2)
        add_edge!(with_loop, 1, 1)
        @test_throws ArgumentError core_number(with_loop, IGraphAlg())
    end


    @testset "harmonic centrality when available in Graphs.jl" begin
        if isdefined(Graphs, :harmonic_centrality)
            harmonic = getproperty(Graphs, :harmonic_centrality)
            g = path_graph(4)
            @test harmonic(g, IGraphAlg()) ≈ [11 / 18, 5 / 6, 5 / 6, 11 / 18]
            @test harmonic(g, IGraphAlg(); normalize=false) ≈ [11 / 6, 5 / 2, 5 / 2, 11 / 6]
        end
    end

    @testset "parameter validation" begin
        g = path_graph(3)
        @test_throws ArgumentError pagerank(g, IGraphAlg(); α=1.5)
        @test_throws ArgumentError betweenness_centrality(g, IGraphAlg(); endpoints=true)
    end
end


@testset "native Leiden and modularity matrix" begin
    g = cycle_graph(8)

    leiden = IGraphs.community_leiden(g)
    @test length(leiden.membership) == nv(g)
    @test leiden.n_communities == length(unique(leiden.membership))
    @test all(v -> 1 <= v <= leiden.n_communities, leiden.membership)
    @test isfinite(leiden.quality)

    matrix = IGraphs.modularity_matrix(g)
    @test size(matrix) == (nv(g), nv(g))
    @test all(isfinite, matrix)
    @test matrix ≈ matrix'

    @test_throws ArgumentError IGraphs.modularity_matrix(path_digraph(4))

    weighted = IGraphs.modularity_matrix(g; weights=ones(ne(g)), resolution=0.8)
    @test size(weighted) == size(matrix)

    direct = IGraph(g)
    direct_leiden = IGraphs.community_leiden(direct)
    @test length(direct_leiden.membership) == nv(direct)
    @test size(IGraphs.modularity_matrix(direct)) == size(matrix)

    @test_throws ArgumentError IGraphs.community_leiden(path_digraph(4))
    @test_throws ArgumentError IGraphs.community_leiden(g; resolution=0)
    @test_throws ArgumentError IGraphs.community_leiden(g; beta=-1)
    @test_throws ArgumentError IGraphs.community_leiden(g; n_iterations=0)
    @test_throws DimensionMismatch IGraphs.community_leiden(g; weights=ones(ne(g) + 1))
    @test_throws ArgumentError IGraphs.community_leiden(g; weights=fill(-1.0, ne(g)))
    @test_throws DimensionMismatch IGraphs.modularity_matrix(g; weights=ones(ne(g) + 1))
    @test_throws ArgumentError IGraphs.modularity_matrix(g; resolution=0)
    @test_throws ArgumentError IGraphs.modularity_matrix(g; weights=fill(Inf, ne(g)))
end
